*&---------------------------------------------------------------------*
*& Report  ZLC_LEGACY_UPLOAD
*&---------------------------------------------------------------------*
*& LETTER OF CREDIT - LEGACY DATA UPLOADER   (12.12.2026)
*& Same design as ZBG_LEGACY_UPLOAD. Aligned with ZICG_PRG_APLC_008.
*&
*& SCOPE
*&   - LIVE LCs (LC_STATUS 99), current state, VERSB 00, REL/NXT_SEQ 99.
*&   - CLOSED LCs (LC_STATUS 97) - LCCLOSE bhara ho to LC Closed banegi.
*&     LCREASON mandatory (N/E/C/B/O), O ho to LCOTHRSN bhi.
*&   - SAP generates the internal LC number (SNRO ZCS_LCNUM, company
*&     code wise, interval = last 2 digits of Fiscal Year) like the dialog.
*&   - External LC No. (LCDOCNO, bank LC number) is the KEY:
*&        * mandatory, unique per Company Code
*&        * re-run safety  - LC already in SAP with that number = skipped
*&        * attachment matching - file name carries the External LC No.
*&   - One LC can have up to 5 POs: repeat the row with the same
*&     External LC No. (only EBELN / LCAMT needed in the extra rows).
*&   - Bank LC limit (ZICG_TA_BANK_LT) is NOT uploaded - maintain it first.
*&   - BoE already done against the LC before go-live are NOT loaded.
*&     LC balance in BoE screen = LC Real Value - BoE in SAP.
*&
*& HOW IT RUNS
*&   Round 1  : LC file  (Test Run -> Update Run)
*&   Round 2+ : Attachment folder only - any time, any number of times.
*&              Both can also be given in the same run.
*&
*& LC FILE (tab-delimited text saved from the Excel template)
*&   Row 1 = technical field names (columns matched by NAME, any order)
*&   Row 2 = description (skipped).  Data from row 3.
*&   Any ZICG_TA_MMLCAPPL / ZICG_TA_LCAP_TRN field can be a column;
*&   system-controlled fields are ignored with a warning (INIT_BLACKLIST).
*&   ADDI_COND1 (46A) / ADDI_COND2 (47A) full text goes to long text
*&   ZLC / Z46A / Z47A, first line stays in the header field (as dialog).
*&
*& DERIVED BY THE PROGRAM (not taken from the file)
*&   LC number, LC_STATUS 99 (97 if LCCLOSE given), STATUS X, VERSB 00,
*&   REL_SEQ / NXT_SEQ 99, ZZPOSTFIN_CLR X, GJAHR (blank = FY of LC date),
*&   WAERS (from PO), HKTID (T012K, only if one account), LCINTDT,
*&   EXPDATE (blank = 44C + 21 days, same as dialog), SGST (= CGST),
*&   AMT_OF_MATERIAL (blank = total PO LC Amount), AMT_OF_LC,
*&   LCREALAMT (LC Amount + Tolerance %), UTILAMNT (INR value),
*&   PO_BALANCE, LATEST_SHIP_DATE, PO line data from EKKO / EKPO,
*&   document checkboxes (from attachments), release history row (99).
*&
*& ATTACHMENT FILE NAME :  <External LC No>_<DocType>.<ext>
*&   '/' and other characters not allowed in a file name -> '-'
*&     SBI/LC/2025/0091  ->  SBI-LC-2025-0091_EX.pdf
*&   The 10-digit SAP LC number also works:  2026000012_EX.pdf
*&   PO Purchase Order Copy    PI Proforma Invoice   EX Bank LC Copy
*&   OD Other Document         AL Amendment Letter   BC Bank Closure Conf.
*&   Anything after the 2-character type is ignored (EX1, EX2 ...).
*&
*& NOTE: EXISTS( SELECT ... ) is not supported on this system - all
*& existence checks use COUNT(*) into a variable.
*&---------------------------------------------------------------------*
REPORT zlc_legacy_upload.

TYPE-POOLS: slis.

TABLES: zicg_ta_mmlcappl.

*&---------------------------------------------------------------------*
*& CONSTANTS
*&---------------------------------------------------------------------*
CONSTANTS:
  c_tab       TYPE c VALUE cl_abap_char_utilities=>horizontal_tab,
  c_ok        TYPE c VALUE 'S',
  c_warn      TYPE c VALUE 'W',
  c_err       TYPE c VALUE 'E',
* ---- LC status codes, same as ZICG_PRG_APLC_008_TOP ----
  c_under_pro TYPE numc2 VALUE '00',
  c_pend_appr TYPE numc2 VALUE '01',
  c_pend_apli TYPE numc2 VALUE '02',
  c_applied   TYPE numc2 VALUE '03',
  c_live      TYPE numc2 VALUE '99',
  c_complete  TYPE numc2 VALUE '97',
  c_fin_lvl   TYPE numc2 VALUE '99',
  c_loc_waers TYPE waers VALUE 'INR',
  c_max_po    TYPE i     VALUE 5,
* ---- 46A / 47A long text, same as dialog EDIT_LC_LONG_TEXT ----
  c_txt_obj   TYPE thead-tdobject VALUE 'ZLC',
  c_txt_46a   TYPE thead-tdid     VALUE 'Z46A',
  c_txt_47a   TYPE thead-tdid     VALUE 'Z47A',
  c_nr_obj    TYPE inri-object    VALUE 'ZCS_LCNUM'.

*&--- attachment document types ---------------------------------------*
CONSTANTS:
  c_doc_po TYPE c LENGTH 2 VALUE 'PO',     "Purchase Order Copy
  c_doc_pi TYPE c LENGTH 2 VALUE 'PI',     "Proforma Invoice
  c_doc_ex TYPE c LENGTH 2 VALUE 'EX',     "Bank LC Copy (External LC)
  c_doc_od TYPE c LENGTH 2 VALUE 'OD',     "Other Document
  c_doc_al TYPE c LENGTH 2 VALUE 'AL',     "Amendment Letter
  c_doc_bc TYPE c LENGTH 2 VALUE 'BC'.     "Bank Closure Confirmation

*&---------------------------------------------------------------------*
*& TYPES
*&---------------------------------------------------------------------*
* ---------- generic file row (header-based) ----------
TYPES: BEGIN OF ty_cell,
         name  TYPE string,
         value TYPE string,
       END OF ty_cell,
       tt_cell TYPE STANDARD TABLE OF ty_cell WITH NON-UNIQUE KEY name,
       BEGIN OF ty_row,
         row   TYPE i,              "line number in the file
         key   TYPE string,         "normalised External LC No
         cells TYPE tt_cell,
       END OF ty_row,
       tt_row TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.

* ---------- attachments ----------
TYPES: BEGIN OF ty_f_att,
         key       TYPE string,                  "normalised Ext. LC No / SAP no
         doc_type  TYPE c LENGTH 2,
         file_name TYPE c LENGTH 120,
         fullpath  TYPE string,
         seq       TYPE i,
       END OF ty_f_att.

* ---------- LCs accepted from the LC file in this run ----------
TYPES: BEGIN OF ty_good,
         key      TYPE string,                       "normalised Ext. LC No
         lcintnum TYPE zicg_ta_mmlcappl-lcintnum,    "blank in test run
         lcdocno  TYPE zicg_ta_mmlcappl-lcdocno,
         status   TYPE zicg_ta_mmlcappl-lc_status,
       END OF ty_good.

* ---------- LCs that received files in this run ----------
TYPES: BEGIN OF ty_attlc,
         key      TYPE string,
         lcintnum TYPE zicg_ta_mmlcappl-lcintnum,
       END OF ty_attlc.

* ---------- house banks touched by the LC file (limit check) ----------
TYPES: BEGIN OF ty_bank,
         bukrs  TYPE zicg_ta_mmlcappl-bukrs,
         hbkid  TYPE zicg_ta_mmlcappl-hbkid,
         amount TYPE p LENGTH 16 DECIMALS 2,
       END OF ty_bank.

* ---------- PO amount used by LCs of this file (test + update) ----------
TYPES: BEGIN OF ty_po_use,
         ebeln  TYPE ekko-ebeln,
         amount TYPE p LENGTH 16 DECIMALS 2,
       END OF ty_po_use.

* ---------- LOG ----------
TYPES: BEGIN OF ty_log,
         light  TYPE c LENGTH 1,          "1 red / 2 yellow / 3 green
         object TYPE c LENGTH 14,
         row    TYPE i,
         key1   TYPE c LENGTH 30,         "External LC No / bank
         key2   TYPE c LENGTH 20,         "SAP LC No / field / doc
         msgty  TYPE c LENGTH 1,
         text   TYPE c LENGTH 200,
       END OF ty_log.

*&---------------------------------------------------------------------*
*& GLOBAL DATA
*&---------------------------------------------------------------------*
DATA: gt_head_lc TYPE string_table,
      gt_rows_lc TYPE tt_row,
      gt_f_att   TYPE STANDARD TABLE OF ty_f_att,
      gt_good    TYPE STANDARD TABLE OF ty_good,
      gt_attlc   TYPE STANDARD TABLE OF ty_attlc,
      gt_bank    TYPE STANDARD TABLE OF ty_bank,
      gt_po_use  TYPE STANDARD TABLE OF ty_po_use,
      gt_black   TYPE string_table.

DATA: gt_log TYPE STANDARD TABLE OF ty_log,
      gs_log TYPE ty_log.

DATA: gv_cnt_ok TYPE i,
      gv_cnt_wa TYPE i,
      gv_cnt_er TYPE i.

*&---------------------------------------------------------------------*
*& SELECTION SCREEN
*&---------------------------------------------------------------------*
SELECTION-SCREEN BEGIN OF BLOCK b0 WITH FRAME TITLE TEXT-b00.
PARAMETERS: p_bukrs TYPE zicg_ta_mmlcappl-bukrs OBLIGATORY MEMORY ID buk.
SELECTION-SCREEN END OF BLOCK b0.

SELECTION-SCREEN BEGIN OF BLOCK b3 WITH FRAME TITLE TEXT-b03.
PARAMETERS: p_lcfile TYPE localfile.       "LC file (Round 1)
SELECTION-SCREEN END OF BLOCK b3.

SELECTION-SCREEN BEGIN OF BLOCK b6 WITH FRAME TITLE TEXT-b06.
PARAMETERS: p_attdir TYPE localfile.       "Attachment folder (Round 2+)
SELECTION-SCREEN END OF BLOCK b6.

SELECTION-SCREEN BEGIN OF BLOCK b4 WITH FRAME TITLE TEXT-b04.
PARAMETERS: p_test AS CHECKBOX DEFAULT 'X'. "Test Run (no DB update)
SELECTION-SCREEN END OF BLOCK b4.

*&---------------------------------------------------------------------*
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_lcfile.
  PERFORM f4_file CHANGING p_lcfile.
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_attdir.
  PERFORM f4_folder CHANGING p_attdir.

AT SELECTION-SCREEN.
  IF sy-ucomm = 'ONLI' AND p_lcfile IS INITIAL AND p_attdir IS INITIAL.
    MESSAGE 'Give the LC file and / or the attachment folder' TYPE 'E'.
  ENDIF.

*&---------------------------------------------------------------------*
START-OF-SELECTION.

  PERFORM init_blacklist.

  PERFORM read_file USING p_lcfile 'LC FILE' CHANGING gt_head_lc gt_rows_lc.
  PERFORM process_lc.

* attachments after the LCs, so an LC created in this run gets its docs
  PERFORM scan_attachment_folder.
  PERFORM process_attachments.

* end-of-run checks (log only)
  PERFORM check_lc_docs.
  PERFORM check_bank_limit.

END-OF-SELECTION.

  PERFORM show_log.

*&---------------------------------------------------------------------*
*&      Form  F4_FILE
*&---------------------------------------------------------------------*
FORM f4_file CHANGING pc_file TYPE localfile.

  DATA: lt_files TYPE filetable,
        ls_file  TYPE file_table,
        lv_rc    TYPE i.

  CALL METHOD cl_gui_frontend_services=>file_open_dialog
    EXPORTING
      window_title            = 'Select upload file'
      file_filter             = 'Text files (*.txt)|*.txt|All files (*.*)|*.*'
    CHANGING
      file_table              = lt_files
      rc                      = lv_rc
    EXCEPTIONS
      file_open_dialog_failed = 1
      cntl_error              = 2
      error_no_gui            = 3
      not_supported_by_gui    = 4
      OTHERS                  = 5.

  CHECK sy-subrc = 0.
  READ TABLE lt_files INTO ls_file INDEX 1.
  CHECK sy-subrc = 0.
  pc_file = ls_file-filename.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  F4_FOLDER
*&---------------------------------------------------------------------*
FORM f4_folder CHANGING pc_dir TYPE localfile.

  DATA: lv_dir  TYPE string,
        lv_init TYPE string.

  lv_init = pc_dir.

  CALL METHOD cl_gui_frontend_services=>directory_browse
    EXPORTING
      window_title         = 'Select the folder holding the LC documents'
      initial_folder       = lv_init
    CHANGING
      selected_folder      = lv_dir
    EXCEPTIONS
      cntl_error           = 1
      error_no_gui         = 2
      not_supported_by_gui = 3
      OTHERS               = 4.

  CHECK sy-subrc = 0.
  CHECK lv_dir IS NOT INITIAL.
  pc_dir = lv_dir.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  ADD_LOG
*&---------------------------------------------------------------------*
FORM add_log USING pv_obj  TYPE csequence
                   pv_row  TYPE i
                   pv_key1 TYPE any
                   pv_key2 TYPE any
                   pv_ty   TYPE c
                   pv_txt  TYPE any.

  CLEAR gs_log.
  gs_log-object = pv_obj.
  gs_log-row    = pv_row.
  gs_log-key1   = pv_key1.
  gs_log-key2   = pv_key2.
  gs_log-msgty  = pv_ty.
  gs_log-text   = pv_txt.

  CASE pv_ty.
    WHEN c_ok.   gs_log-light = '3'. gv_cnt_ok = gv_cnt_ok + 1.
    WHEN c_warn. gs_log-light = '2'. gv_cnt_wa = gv_cnt_wa + 1.
    WHEN OTHERS. gs_log-light = '1'. gv_cnt_er = gv_cnt_er + 1.
  ENDCASE.

  APPEND gs_log TO gt_log.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  INIT_BLACKLIST
*&      Columns the program fills itself (or are out of scope). If they
*&      come in the LC file they are ignored with a warning.
*&---------------------------------------------------------------------*
FORM init_blacklist.

  gt_black = VALUE #(
    ( `MANDT` )        ( `LCINTNUM` )     ( `VERSB` )        ( `STATUS` )
    ( `LC_STATUS` )    ( `REL_SEQ` )      ( `NXT_SEQ` )      ( `LC_ZZVERTY` )
    ( `ZZPOSTFIN_CLR` ) ( `LCINTDT` )     ( `ERNAM` )        ( `SUBMIT_DT` )
    ( `REJ_REASON` )   ( `LCREALAMT` )    ( `UTILAMNT` )     ( `PO_BALANCE` )
    ( `LATEST_SHIP_DATE` ) ( `AMT_OF_LC` ) ( `AMT_IN_WORD` ) ( `SGST` )
    ( `HKTID` )        ( `PO_COPY` )      ( `PI_COPY` )      ( `ZZOTHDOC` )
    ( `ZZAMENDLTR` )   ( `ZZEXTLCCOPY` )  ( `ZZBANKCLOSE` )  ( `NXT_SEQ` )
    ( `ZEILE` )        ( `AEDAT` )        ( `POVAL` )        ( `REQNO` ) ).

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  NORM_KEY
*&      External LC No -> file-name-safe key, used for grouping the PO
*&      rows of one LC and for matching attachment file names.
*&      SBI/LC/2025/0091 -> SBI-LC-2025-0091
*&---------------------------------------------------------------------*
FORM norm_key USING    pv_in  TYPE any
              CHANGING cv_out TYPE string.

  cv_out = pv_in.
  CONDENSE cv_out.
  TRANSLATE cv_out TO UPPER CASE.
  REPLACE ALL OCCURRENCES OF REGEX '[/\\:*?"<>| ]' IN cv_out WITH '-'.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  READ_FILE   (header-based, tab-delimited)
*&      Row 1 = technical names -> CT_HEAD
*&      Row 2 = description (skipped)
*&      Row 3+ = data -> CT_ROWS (only non-blank cells are kept)
*&---------------------------------------------------------------------*
FORM read_file USING    pv_path TYPE localfile
                        pv_obj  TYPE csequence
               CHANGING ct_head TYPE string_table
                        ct_rows TYPE tt_row.

  DATA: lt_raw  TYPE string_table,
        lt_val  TYPE string_table,
        lv_line TYPE string,
        lv_chk  TYPE string,
        lv_head TYPE string,
        lv_val  TYPE string,
        lv_idx  TYPE i,
        lv_col  TYPE i,
        lv_len  TYPE i,
        lv_str  TYPE string,
        ls_row  TYPE ty_row,
        ls_cell TYPE ty_cell.

  CLEAR: ct_head, ct_rows.
  CHECK pv_path IS NOT INITIAL.

  lv_str = pv_path.

  CALL METHOD cl_gui_frontend_services=>gui_upload
    EXPORTING
      filename = lv_str
      filetype = 'ASC'
    CHANGING
      data_tab = lt_raw
    EXCEPTIONS
      OTHERS   = 19.

  IF sy-subrc <> 0.
    PERFORM add_log USING pv_obj 0 pv_path space c_err
                          'File could not be read - check the path'.
    RETURN.
  ENDIF.

  LOOP AT lt_raw INTO lv_line.
    lv_idx = sy-tabix.

*   ---- row 1 : technical names ----
    IF lv_idx = 1.
      SPLIT lv_line AT c_tab INTO TABLE ct_head.
      LOOP AT ct_head INTO lv_head.
        TRANSLATE lv_head TO UPPER CASE.
        REPLACE ALL OCCURRENCES OF REGEX '[^A-Z0-9_]' IN lv_head WITH ''.  "BOM / quotes / spaces
        MODIFY ct_head FROM lv_head.
      ENDLOOP.
      CONTINUE.
    ENDIF.

*   ---- row 2 : description ----
    CHECK lv_idx > 2.

*   ---- blank line (only tabs) ----
    lv_chk = lv_line.
    REPLACE ALL OCCURRENCES OF c_tab IN lv_chk WITH ''.
    CONDENSE lv_chk.
    CHECK lv_chk IS NOT INITIAL.

    CLEAR ls_row.
    ls_row-row = lv_idx.
    REFRESH lt_val.
    SPLIT lv_line AT c_tab INTO TABLE lt_val.

    LOOP AT ct_head INTO lv_head.
      lv_col = sy-tabix.
      CHECK lv_head IS NOT INITIAL.
      CLEAR lv_val.
      READ TABLE lt_val INTO lv_val INDEX lv_col.
      CHECK sy-subrc = 0.
      CONDENSE lv_val.

*     Excel puts "..." around text that contains special characters
      lv_len = strlen( lv_val ).
      IF lv_len >= 2.
        IF substring( val = lv_val len = 1 ) = '"'
       AND substring( val = lv_val off = lv_len - 1 len = 1 ) = '"'.
          lv_val = substring( val = lv_val off = 1 len = lv_len - 2 ).
          REPLACE ALL OCCURRENCES OF '""' IN lv_val WITH '"'.
          CONDENSE lv_val.
        ENDIF.
      ENDIF.

      CHECK lv_val IS NOT INITIAL.
      CLEAR ls_cell.
      ls_cell-name  = lv_head.
      ls_cell-value = lv_val.
      APPEND ls_cell TO ls_row-cells.

      IF lv_head = 'LCDOCNO'.
        PERFORM norm_key USING lv_val CHANGING ls_row-key.
      ENDIF.
    ENDLOOP.

    APPEND ls_row TO ct_rows.
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  CHECK_HEADERS_LC
*&      Column must be a field of the LC header (ZICG_TA_MMLCAPPL) or
*&      of the PO line (ZICG_TA_LCAP_TRN).
*&---------------------------------------------------------------------*
FORM check_headers_lc USING pt_head TYPE string_table.

  DATA: lv_head TYPE string,
        ls_hdr  TYPE zicg_ta_mmlcappl,
        ls_trn  TYPE zicg_ta_lcap_trn,
        lv_fnd  TYPE c.
  FIELD-SYMBOLS <lv_any> TYPE any.

  LOOP AT pt_head INTO lv_head.
    CHECK lv_head IS NOT INITIAL.

    READ TABLE gt_black WITH KEY table_line = lv_head TRANSPORTING NO FIELDS.
    IF sy-subrc = 0.
      PERFORM add_log USING 'LC FILE' 1 lv_head space c_warn
                            'System-controlled field - column ignored (program fills it)'.
      CONTINUE.
    ENDIF.

    CLEAR lv_fnd.
    ASSIGN COMPONENT lv_head OF STRUCTURE ls_hdr TO <lv_any>.
    IF sy-subrc = 0.
      lv_fnd = 'X'.
    ENDIF.
    ASSIGN COMPONENT lv_head OF STRUCTURE ls_trn TO <lv_any>.
    IF sy-subrc = 0.
      lv_fnd = 'X'.
    ENDIF.
    IF lv_fnd IS INITIAL.
      PERFORM add_log USING 'LC FILE' 1 lv_head space c_warn
                            'Column not found in ZICG_TA_MMLCAPPL / ZICG_TA_LCAP_TRN - ignored (check the name)'.
    ENDIF.
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  CHECK_MAND_COLS
*&---------------------------------------------------------------------*
FORM check_mand_cols USING    pt_head TYPE string_table
                              pt_need TYPE string_table
                              pv_obj  TYPE csequence
                     CHANGING pc_ok   TYPE c.

  DATA lv_need TYPE string.

  pc_ok = 'X'.
  LOOP AT pt_need INTO lv_need.
    READ TABLE pt_head WITH KEY table_line = lv_need TRANSPORTING NO FIELDS.
    IF sy-subrc <> 0.
      CLEAR pc_ok.
      PERFORM add_log USING pv_obj 1 lv_need space c_err
                            'Mandatory column missing in header row - file not processed'.
    ENDIF.
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  CONV_DATE   (DD.MM.YYYY -> internal, user format independent)
*&      Also accepts DD/MM/YYYY and DD-MM-YYYY
*&---------------------------------------------------------------------*
FORM conv_date USING    pv_in  TYPE any
               CHANGING pc_out TYPE d
                        pc_ok  TYPE c.

  DATA: lv_c  TYPE string,
        lv_dd TYPE string,
        lv_mm TYPE string,
        lv_yy TYPE string,
        lv_nd TYPE n LENGTH 2,
        lv_nm TYPE n LENGTH 2,
        lv_d  TYPE d.

  CLEAR: pc_out, pc_ok.
  lv_c = pv_in.
  CONDENSE lv_c NO-GAPS.

  IF lv_c IS INITIAL.
    pc_ok = 'X'.                 "blank date is allowed
    RETURN.
  ENDIF.

  TRANSLATE lv_c USING '/.-.'.
  SPLIT lv_c AT '.' INTO lv_dd lv_mm lv_yy.

  IF lv_dd IS INITIAL OR lv_mm IS INITIAL
  OR strlen( lv_dd ) > 2 OR strlen( lv_mm ) > 2 OR strlen( lv_yy ) <> 4
  OR lv_dd CN '0123456789' OR lv_mm CN '0123456789' OR lv_yy CN '0123456789'.
    RETURN.
  ENDIF.

  lv_nd = lv_dd.
  lv_nm = lv_mm.
  CONCATENATE lv_yy lv_nm lv_nd INTO lv_d.

  CALL FUNCTION 'DATE_CHECK_PLAUSIBILITY'
    EXPORTING
      date                      = lv_d
    EXCEPTIONS
      plausibility_check_failed = 1
      OTHERS                    = 2.

  IF sy-subrc = 0.
    pc_out = lv_d.
    pc_ok  = 'X'.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  CONV_AMT    (char -> number, comma / quote / % safe)
*&---------------------------------------------------------------------*
FORM conv_amt USING    pv_in  TYPE any
              CHANGING pc_out TYPE any
                       pc_ok  TYPE c.

  DATA lv_c TYPE string.

  CLEAR: pc_out, pc_ok.
  lv_c = pv_in.
  REPLACE ALL OCCURRENCES OF ',' IN lv_c WITH ''.
  REPLACE ALL OCCURRENCES OF '"' IN lv_c WITH ''.
  REPLACE ALL OCCURRENCES OF '%' IN lv_c WITH ''.
  CONDENSE lv_c NO-GAPS.

  IF lv_c IS INITIAL.
    pc_ok = 'X'.
    RETURN.
  ENDIF.

  IF lv_c CO '0123456789.-'.
    TRY.
        pc_out = lv_c.
        pc_ok  = 'X'.
      CATCH cx_sy_conversion_error cx_sy_arithmetic_error.
        CLEAR pc_ok.
    ENDTRY.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  ALPHA_IN
*&---------------------------------------------------------------------*
FORM alpha_in CHANGING pc_val TYPE any.
  CALL FUNCTION 'CONVERSION_EXIT_ALPHA_INPUT'
    EXPORTING
      input  = pc_val
    IMPORTING
      output = pc_val.
ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  MAP_ROW
*&      File cell -> component with the same name in CS_DB (header or
*&      PO line). Conversion by DDIC type: date / number / char (+ ALPHA).
*&      PV_TRN = 'X' : PO line - a field that also exists in the header
*&      (ZICG_TA_MMLCAPPL) is NOT mapped here, so it is not mapped twice.
*&      Blacklisted columns are skipped.
*&---------------------------------------------------------------------*
FORM map_row USING    ps_row  TYPE ty_row
                      pv_key  TYPE any
                      pv_trn  TYPE c
             CHANGING cs_db   TYPE any
                      cv_err  TYPE c.

  DATA: ls_cell   TYPE ty_cell,
        lo_type   TYPE REF TO cl_abap_typedescr,
        lo_elem   TYPE REF TO cl_abap_elemdescr,
        lv_ok     TYPE c,
        lv_txt    TYPE string,
        lv_fixval TYPE string,
        lv_fixres TYPE c,
        ls_hdr    TYPE zicg_ta_mmlcappl.

  FIELD-SYMBOLS: <lv_fld>  TYPE any,
                 <lv_skip> TYPE any.

  CLEAR cv_err.

  LOOP AT ps_row-cells INTO ls_cell.

    READ TABLE gt_black WITH KEY table_line = ls_cell-name TRANSPORTING NO FIELDS.
    CHECK sy-subrc <> 0.

    IF pv_trn = 'X'.
      ASSIGN COMPONENT ls_cell-name OF STRUCTURE ls_hdr TO <lv_skip>.
      CHECK sy-subrc <> 0.
    ENDIF.

    ASSIGN COMPONENT ls_cell-name OF STRUCTURE cs_db TO <lv_fld>.
    CHECK sy-subrc = 0.

    lo_type = cl_abap_typedescr=>describe_by_data( <lv_fld> ).

    CASE lo_type->type_kind.

      WHEN cl_abap_typedescr=>typekind_date.
        PERFORM conv_date USING ls_cell-value CHANGING <lv_fld> lv_ok.
        IF lv_ok IS INITIAL.
          lv_txt = |{ ls_cell-name }: '{ ls_cell-value }' is not a valid date (DD.MM.YYYY)|.
          PERFORM add_log USING 'LC FILE' ps_row-row pv_key ls_cell-name c_err lv_txt.
          cv_err = 'X'.
        ENDIF.

      WHEN cl_abap_typedescr=>typekind_packed  OR cl_abap_typedescr=>typekind_int
        OR cl_abap_typedescr=>typekind_float   OR cl_abap_typedescr=>typekind_decfloat16
        OR cl_abap_typedescr=>typekind_decfloat34.
        PERFORM conv_amt USING ls_cell-value CHANGING <lv_fld> lv_ok.
        IF lv_ok IS INITIAL.
          lv_txt = |{ ls_cell-name }: '{ ls_cell-value }' is not a valid number|.
          PERFORM add_log USING 'LC FILE' ps_row-row pv_key ls_cell-name c_err lv_txt.
          cv_err = 'X'.
        ENDIF.

      WHEN OTHERS.
        lo_elem ?= lo_type.

*       Dropdown fields with domain fixed values - accept the KEY or the
*       TEXT, store the key
        CLEAR: lv_fixres, lv_fixval.
        PERFORM fixval_check USING lo_elem ls_cell-value
                             CHANGING lv_fixval lv_fixres lv_txt.
        IF lv_fixres = 'K'.                       " matched key or text
          <lv_fld> = lv_fixval.
          CONTINUE.
        ELSEIF lv_fixres = 'E'.                   " not an allowed value
          lv_txt = |{ ls_cell-name }: '{ ls_cell-value }' not allowed. Use { lv_txt }|.
          PERFORM add_log USING 'LC FILE' ps_row-row pv_key ls_cell-name c_err lv_txt.
          cv_err = 'X'.
          CONTINUE.
        ENDIF.

*       46A / 47A : full text goes to long text, no "cut" warning here
        IF lo_type->type_kind = cl_abap_typedescr=>typekind_char
       AND strlen( ls_cell-value ) > lo_elem->output_length
       AND ls_cell-name <> 'ADDI_COND1' AND ls_cell-name <> 'ADDI_COND2'.
          lv_txt = |{ ls_cell-name }: longer than { lo_elem->output_length } characters - text cut|.
          PERFORM add_log USING 'LC FILE' ps_row-row pv_key ls_cell-name c_warn lv_txt.
        ENDIF.
        <lv_fld> = ls_cell-value.
        IF lo_elem->edit_mask = '==ALPHA'.
          PERFORM alpha_in CHANGING <lv_fld>.
        ENDIF.

    ENDCASE.

  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  FIXVAL_CHECK
*&      Field with domain fixed values (single values only):
*&        CV_RES = ' '  no fixed values -> normal mapping
*&        CV_RES = 'K'  value matched key or text -> CV_VAL = key
*&        CV_RES = 'E'  not allowed -> CV_LIST = allowed values for the log
*&---------------------------------------------------------------------*
FORM fixval_check USING    po_elem TYPE REF TO cl_abap_elemdescr
                           pv_in   TYPE string
                  CHANGING cv_val  TYPE string
                           cv_res  TYPE c
                           cv_list TYPE string.

  DATA: lt_fix TYPE ddfixvalues,
        ls_fix TYPE ddfixvalue,
        lv_in  TYPE string,
        lv_cmp TYPE string.

  CLEAR: cv_val, cv_res, cv_list.

  CHECK po_elem->is_ddic_type( ) = abap_true.

  CALL METHOD po_elem->get_ddic_fixed_values
    RECEIVING
      p_fixed_values = lt_fix
    EXCEPTIONS
      OTHERS         = 1.
  CHECK sy-subrc = 0 AND lt_fix IS NOT INITIAL.

* interval fixed values (BT) - do not validate, take value as it is
  LOOP AT lt_fix INTO ls_fix WHERE option <> 'EQ'.
    RETURN.
  ENDLOOP.

  lv_in = to_upper( pv_in ).
  CONDENSE lv_in.

  LOOP AT lt_fix INTO ls_fix.
    lv_cmp = to_upper( ls_fix-low ).
    CONDENSE lv_cmp.
    IF lv_cmp = lv_in.
      cv_val = ls_fix-low.
      cv_res = 'K'.
      RETURN.
    ENDIF.
    lv_cmp = to_upper( ls_fix-ddtext ).
    CONDENSE lv_cmp.
    IF lv_cmp = lv_in AND lv_cmp IS NOT INITIAL.
      cv_val = ls_fix-low.
      cv_res = 'K'.
      RETURN.
    ENDIF.
  ENDLOOP.

  cv_res = 'E'.
  LOOP AT lt_fix INTO ls_fix.
    lv_cmp = |{ ls_fix-low }={ ls_fix-ddtext }|.
    cv_list = COND #( WHEN cv_list IS INITIAL THEN lv_cmp ELSE |{ cv_list } / { lv_cmp }| ).
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  PROCESS_LC   -> ZICG_TA_MMLCAPPL + ZICG_TA_LCAP_TRN
*&      Rows with the same External LC No. = one LC (one row per PO).
*&      Header values are taken from the FIRST row of the LC.
*&---------------------------------------------------------------------*
FORM process_lc.

  DATA: ls_row  TYPE ty_row,
        lt_need TYPE string_table,
        lt_keys TYPE string_table,
        lv_ok   TYPE c,
        lv_key  TYPE c LENGTH 30.

  CHECK gt_rows_lc IS NOT INITIAL.

  PERFORM check_headers_lc USING gt_head_lc.
  lt_need = VALUE #( ( `LCDOCNO` )  ( `LCDOCDT` ) ( `LC_CATEGORY` ) ( `LIFNR` )
                     ( `VERTICAL` ) ( `EBELN` )   ( `LCAMT` )       ( `LCBNKAMT` )
                     ( `LCTYPE` )   ( `LASTSHIP` ) ( `HBKID` ) ).
  PERFORM check_mand_cols USING gt_head_lc lt_need 'LC FILE' CHANGING lv_ok.
  CHECK lv_ok = 'X'.

* ---- distinct External LC Nos, in file order ----
  LOOP AT gt_rows_lc INTO ls_row.
    IF ls_row-key IS INITIAL.
      PERFORM add_log USING 'LC FILE' ls_row-row space 'LCDOCNO' c_err
                            'External LC No. is mandatory - it is the key of the LC'.
      CONTINUE.
    ENDIF.
    READ TABLE lt_keys WITH KEY table_line = ls_row-key TRANSPORTING NO FIELDS.
    IF sy-subrc <> 0.
      APPEND ls_row-key TO lt_keys.
    ENDIF.
  ENDLOOP.

  LOOP AT lt_keys INTO DATA(lv_ext).
*   template sample rows are never loaded
    IF lv_ext CP 'SAMPLE*'.
      READ TABLE gt_rows_lc INTO ls_row WITH KEY key = lv_ext.
      lv_key = lv_ext.
      PERFORM add_log USING 'LC FILE' ls_row-row lv_key space c_warn
                            'Sample row of the template - skipped'.
      CONTINUE.
    ENDIF.
    PERFORM process_one_lc USING lv_ext.
  ENDLOOP.

  SORT gt_good BY key.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  PROCESS_ONE_LC
*&      One LC = header (first row) + PO lines (all rows of the LC).
*&      Live / Closed, VERSB 00, REL/NXT_SEQ 99. SAP number on update.
*&---------------------------------------------------------------------*
FORM process_one_lc USING pv_ext TYPE string.

  TYPES: BEGIN OF lty_po,
           row    TYPE i,
           trn    TYPE zicg_ta_lcap_trn,
           avail  TYPE p LENGTH 16 DECIMALS 2,
           werks  TYPE ekpo-werks,
         END OF lty_po.

  DATA: ls_row     TYPE ty_row,
        ls_first   TYPE ty_row,
        ls_cell    TYPE ty_cell,
        ls_db      TYPE zicg_ta_mmlcappl,
        ls_trn_h   TYPE zicg_ta_lcap_trn,
        ls_trn     TYPE zicg_ta_lcap_trn,
        lt_po      TYPE STANDARD TABLE OF lty_po,
        ls_po      TYPE lty_po,
        ls_hist    TYPE zlc_rel_hist,
        ls_good    TYPE ty_good,
        ls_bank    TYPE ty_bank,
        ls_use     TYPE ty_po_use,
        ls_ekko    TYPE ekko,
        ls_hdr_chk TYPE zicg_ta_mmlcappl,
        lt_hkt     TYPE STANDARD TABLE OF t012k-hktid,
        lv_err     TYPE c,
        lv_err2    TYPE c,
        lv_row     TYPE i,
        lv_cnt     TYPE i,
        lv_key     TYPE c LENGTH 30,
        lv_txt     TYPE string,
        lv_miss    TYPE string,
        lv_dup     TYPE zicg_ta_mmlcappl-lcintnum,
        lv_uname   TYPE usr02-bname,
        lv_waers   TYPE ekko-waers,
        lv_werks   TYPE ekpo-werks,
        lv_poval   TYPE ekpo-netwr,
        lv_used    TYPE p LENGTH 16 DECIMALS 2,
        lv_sum_lc  TYPE p LENGTH 16 DECIMALS 2,
        lv_pobal   TYPE p LENGTH 16 DECIMALS 2,
        lv_46a     TYPE string,
        lv_47a     TYPE string,
        lv_first   TYPE string,
        lt_wrap    TYPE string_table,
        lv_nr      TYPE inri-nrrangenr,
        lv_new     TYPE zicg_ta_mmlcappl-lcintnum,
        lv_zeile   TYPE i,
        lv_ok      TYPE c.

  FIELD-SYMBOLS <lv_any> TYPE any.

  DEFINE lc_error.
    PERFORM add_log USING 'LC FILE' lv_row lv_key &1 c_err &2.
    RETURN.
  END-OF-DEFINITION.

* ---- first row = header ----
  READ TABLE gt_rows_lc INTO ls_first WITH KEY key = pv_ext.
  lv_row = ls_first-row.
  lv_key = pv_ext.

  PERFORM map_row USING ls_first lv_key ' ' CHANGING ls_db lv_err.
  IF lv_err = 'X'.
    RETURN.                             "conversion error already logged
  ENDIF.
  lv_key = ls_db-lcdocno.

* 46A / 47A full text (header field keeps only the first line)
  READ TABLE ls_first-cells INTO ls_cell WITH KEY name = 'ADDI_COND1'.
  IF sy-subrc = 0. lv_46a = ls_cell-value. ENDIF.
  READ TABLE ls_first-cells INTO ls_cell WITH KEY name = 'ADDI_COND2'.
  IF sy-subrc = 0. lv_47a = ls_cell-value. ENDIF.

* ---- PO lines (all rows of this LC) ----
  PERFORM map_row USING ls_first lv_key 'X' CHANGING ls_trn_h lv_err.
  IF lv_err = 'X'.
    RETURN.
  ENDIF.
  TRANSLATE: ls_trn_h-lctype   TO UPPER CASE,
             ls_trn_h-partship TO UPPER CASE,
             ls_trn_h-tranship TO UPPER CASE.

  LOOP AT gt_rows_lc INTO ls_row WHERE key = pv_ext.
    CLEAR: ls_po, lv_err2.
    ls_trn = ls_trn_h.                         "LC level values (40A, 44C, 43P ...) from the first row
    IF ls_row-row <> ls_first-row.
      CLEAR: ls_trn-ebeln, ls_trn-lcamt.
      PERFORM map_row USING ls_row lv_key 'X' CHANGING ls_trn lv_err2.
      IF lv_err2 = 'X'.
        lv_err = 'X'.
        CONTINUE.
      ENDIF.
*     header fields in an extra PO row are not used
      LOOP AT ls_row-cells INTO ls_cell
           WHERE name <> 'LCDOCNO' AND name <> 'EBELN' AND name <> 'WAERS'.
        ASSIGN COMPONENT ls_cell-name OF STRUCTURE ls_hdr_chk TO <lv_any>.
        IF sy-subrc = 0.
          PERFORM add_log USING 'LC FILE' ls_row-row lv_key ls_cell-name c_warn
                                'Extra PO row of the LC - only PO No. / LC Amount are taken, header values from the first row'.
          EXIT.
        ENDIF.
      ENDLOOP.
    ENDIF.

*   EBELN is in the header table too, so it is read here directly
    CLEAR ls_trn-ebeln.
    READ TABLE ls_row-cells INTO ls_cell WITH KEY name = 'EBELN'.
    IF sy-subrc = 0.
      ls_trn-ebeln = ls_cell-value.
      PERFORM alpha_in CHANGING ls_trn-ebeln.
    ENDIF.

    ls_po-row = ls_row-row.
    ls_po-trn = ls_trn.
    APPEND ls_po TO lt_po.
  ENDLOOP.
  IF lv_err = 'X'.
    RETURN.
  ENDIF.

* ---- normalise code fields (Excel: mixed case) ----
  IF ls_db-bukrs IS INITIAL.
    ls_db-bukrs = p_bukrs.
  ENDIF.
  TRANSLATE: ls_db-bukrs        TO UPPER CASE,
             ls_db-lc_category  TO UPPER CASE,
             ls_db-vertical     TO UPPER CASE,
             ls_db-hbkid        TO UPPER CASE,
             ls_db-waers        TO UPPER CASE,
             ls_db-lcreason     TO UPPER CASE,
             ls_db-confirm_inst TO UPPER CASE.

* =================================================================
* STEP 1 : External LC No - the key of the legacy LC
* =================================================================
  IF ls_db-lcdocno IS INITIAL.
    lc_error 'LCDOCNO' 'External LC No. is mandatory - it is the key of the LC'.
  ENDIF.

* re-run safety : already loaded / already in SAP -> skip, never duplicate
  CLEAR lv_dup.
  SELECT lcintnum UP TO 1 ROWS FROM zicg_ta_mmlcappl INTO lv_dup
    WHERE bukrs   = p_bukrs
      AND lcdocno = ls_db-lcdocno
      AND status  = 'X'
    ORDER BY lcintnum.
  ENDSELECT.
  IF lv_dup IS NOT INITIAL.
    lv_txt = |Already in SAP as LC { lv_dup } - LC skipped|.
    PERFORM add_log USING 'LC FILE' lv_row lv_key lv_dup c_warn lv_txt.
    RETURN.
  ENDIF.

* =================================================================
* STEP 2 : identification
* =================================================================
  IF ls_db-bukrs <> p_bukrs.
    lc_error ls_db-bukrs 'Company Code does not match the selection screen'.
  ENDIF.

  IF ls_db-lc_category <> 'DOM' AND ls_db-lc_category <> 'FRGN'.
    lc_error 'LC_CATEGORY' 'LC Category must be DOM (Domestic) or FRGN (Foreign)'.
  ENDIF.

  IF ls_db-lifnr IS INITIAL.
    lc_error 'LIFNR' 'Vendor is mandatory'.
  ENDIF.
  CLEAR lv_cnt.
  SELECT COUNT(*) FROM lfa1 INTO lv_cnt WHERE lifnr = ls_db-lifnr.
  IF lv_cnt = 0.
    lc_error ls_db-lifnr 'Vendor does not exist in LFA1'.
  ENDIF.

  IF ls_db-vertical IS INITIAL.
    lc_error 'VERTICAL' 'Vertical is mandatory'.
  ENDIF.
  CLEAR lv_cnt.
  SELECT COUNT(*) FROM zibs_bg_vertical INTO lv_cnt WHERE zzvertical = ls_db-vertical.
  IF lv_cnt = 0.
    lc_error ls_db-vertical 'Vertical does not exist in ZIBS_BG_VERTICAL'.
  ENDIF.

* ---- release strategy (dialog falls back to 01-99, so warning only) ----
  PERFORM check_rel_strg USING ls_db CHANGING lv_ok.
  IF lv_ok IS INITIAL.
    PERFORM add_log USING 'LC FILE' lv_row lv_key ls_db-vertical c_warn
                          'No LC release strategy in ZLC_REL_STRG for this Co.Code / Vertical - amendment / closure will use 01-99'.
  ENDIF.

* =================================================================
* STEP 3 : dates, fiscal year, number range
* =================================================================
  IF ls_db-lcdocdt IS INITIAL.
    lc_error 'LCDOCDT' 'External LC Date is mandatory'.
  ENDIF.
  IF ls_db-lcdocdt > sy-datum.
    lc_error 'LCDOCDT' 'External LC Date cannot be a future date'.
  ENDIF.

  IF ls_db-gjahr IS INITIAL.
    CALL FUNCTION 'FTI_FISCAL_YEAR_MONTH_GET'
      EXPORTING
        i_bukrs = ls_db-bukrs
        i_budat = ls_db-lcdocdt
      IMPORTING
        e_gjahr = ls_db-gjahr
      EXCEPTIONS
        OTHERS  = 1.
    IF sy-subrc <> 0 OR ls_db-gjahr IS INITIAL.
      lc_error 'GJAHR' 'Fiscal Year could not be found for the External LC Date - add column GJAHR'.
    ENDIF.
  ENDIF.

  lv_nr = ls_db-gjahr+2(2).                          "FY 2026 -> interval 26 (same as dialog)
  CLEAR lv_cnt.
  SELECT COUNT(*) FROM nriv INTO lv_cnt
    WHERE object    = c_nr_obj
      AND subobject = ls_db-bukrs
      AND nrrangenr = lv_nr.
  IF lv_cnt = 0.
    lv_txt = |LC number range { lv_nr } not maintained in SNRO ZCS_LCNUM for Co.Code { ls_db-bukrs } (FY { ls_db-gjahr })|.
    lc_error 'GJAHR' lv_txt.
  ENDIF.

  IF ls_trn_h-lastship IS INITIAL.
    lc_error 'LASTSHIP' '44C Latest Shipment Date is mandatory'.
  ENDIF.
  IF ls_db-expdate IS INITIAL.
    ls_db-expdate = ls_trn_h-lastship + 21.          "same as dialog: 44C + 21
    PERFORM add_log USING 'LC FILE' lv_row lv_key 'EXPDATE' c_warn
                          '31D Expiry Date blank - taken as 44C + 21 days'.
  ENDIF.
  IF ls_db-expdate <= ls_db-lcdocdt.
    lc_error 'EXPDATE' '31D Expiry Date must be later than the External LC Date'.
  ENDIF.
  IF ls_trn_h-lastship > ls_db-expdate.
    lc_error 'LASTSHIP' '44C Latest Shipment Date cannot be after the 31D Expiry Date'.
  ENDIF.

* =================================================================
* STEP 4 : PO lines
* =================================================================
  IF lines( lt_po ) > c_max_po.
    lv_txt = |A maximum of { c_max_po } POs is allowed against one LC. Given: { lines( lt_po ) }|.
    lc_error 'EBELN' lv_txt.
  ENDIF.

  CLEAR: lv_waers, lv_werks, lv_sum_lc, lv_pobal.
  LOOP AT lt_po INTO ls_po.
    DATA(lv_tabix) = sy-tabix.
    lv_row = ls_po-row.

    IF ls_po-trn-ebeln IS INITIAL.
      lc_error 'EBELN' 'Purchase Order No. is blank'.
    ENDIF.
    IF ls_po-trn-lcamt <= 0.
      lc_error 'LCAMT' 'LC Amount for this PO is blank or zero'.
    ENDIF.
    CLEAR lv_cnt.
    LOOP AT lt_po TRANSPORTING NO FIELDS WHERE trn-ebeln = ls_po-trn-ebeln.
      lv_cnt = lv_cnt + 1.
    ENDLOOP.
    IF lv_cnt > 1.
      lc_error ls_po-trn-ebeln 'Same PO given twice for this LC'.
    ENDIF.

    CLEAR ls_ekko.
    SELECT SINGLE * FROM ekko INTO ls_ekko WHERE ebeln = ls_po-trn-ebeln.
    IF sy-subrc <> 0.
      lc_error ls_po-trn-ebeln 'Purchase Order does not exist'.
    ENDIF.
    IF ls_ekko-bukrs <> ls_db-bukrs.
      lc_error ls_po-trn-ebeln 'Purchase Order does not belong to this Company Code'.
    ENDIF.
    IF ls_ekko-lifnr <> ls_db-lifnr.
      lc_error ls_po-trn-ebeln 'Purchase Order does not belong to this Vendor'.
    ENDIF.
    IF lv_waers IS INITIAL.
      lv_waers = ls_ekko-waers.
    ELSEIF lv_waers <> ls_ekko-waers.
      lc_error ls_po-trn-ebeln 'All POs of one LC must have the same currency'.
    ENDIF.

*   PO value (deleted items excluded) - same as GET_PO_AVAILABLE_BALANCE
    CLEAR lv_poval.
    SELECT SUM( netwr ) FROM ekpo INTO lv_poval
      WHERE ebeln = ls_po-trn-ebeln
        AND loekz = space.
    IF ls_po-trn-lcamt > lv_poval.
      lc_error ls_po-trn-ebeln 'LC Amount exceeds PO value'.
    ENDIF.

    PERFORM get_po_used USING ls_po-trn-ebeln CHANGING lv_used.
    ls_po-avail = lv_poval - lv_used.
    IF ls_po-trn-lcamt > ls_po-avail.
      lv_txt = |LC Amount exceeds PO balance { ls_po-avail DECIMALS = 2 } (other LCs already use this PO)|.
      lc_error ls_po-trn-ebeln lv_txt.
    ENDIF.

*   all POs from one plant (same as dialog)
    SELECT werks UP TO 1 ROWS FROM ekpo INTO ls_po-werks
      WHERE ebeln = ls_po-trn-ebeln
        AND loekz = space
      ORDER BY ebelp.
    ENDSELECT.
    IF lv_werks IS INITIAL.
      lv_werks = ls_po-werks.
    ELSEIF ls_po-werks IS NOT INITIAL AND ls_po-werks <> lv_werks.
      lc_error ls_po-trn-ebeln 'PO belongs to a different Plant than the other POs'.
    ENDIF.

*   PO line data, same as screen 101
    lv_zeile = lv_zeile + 1.
    ls_po-trn-zeile = lv_zeile.
    ls_po-trn-aedat = ls_ekko-bedat.
    ls_po-trn-zterm = ls_ekko-zterm.
    ls_po-trn-inco1 = ls_ekko-inco1.
    ls_po-trn-poval = lv_poval.
    ls_po-trn-waers = ls_ekko-waers.

    lv_sum_lc = lv_sum_lc + ls_po-trn-lcamt.
    lv_pobal  = lv_pobal + ls_po-avail - ls_po-trn-lcamt.
    MODIFY lt_po FROM ls_po INDEX lv_tabix.
  ENDLOOP.
  lv_row = ls_first-row.

* ---- currency / exchange rate ----
  IF ls_db-waers IS INITIAL.
    ls_db-waers = lv_waers.
  ELSEIF ls_db-waers <> lv_waers.
    lc_error ls_db-waers 'Currency is different from the PO currency'.
  ENDIF.
  IF ls_db-lc_category = 'FRGN' AND ls_db-wkurs <= 0.
    lc_error 'WKURS' 'Exchange Rate is mandatory for a Foreign LC'.
  ENDIF.
  IF ls_db-lc_category = 'DOM' AND ls_db-waers <> c_loc_waers.
    PERFORM add_log USING 'LC FILE' lv_row lv_key ls_db-waers c_warn
                          'Domestic LC with a non-INR PO currency - please check'.
  ENDIF.
  IF ls_db-waers <> c_loc_waers AND ls_db-wkurs <= 0.
    lc_error 'WKURS' 'Exchange Rate is mandatory when the currency is not INR'.
  ENDIF.

* =================================================================
* STEP 5 : LC terms
* =================================================================
  IF ls_db-lcbnkamt <= 0.
    lc_error 'LCBNKAMT' 'LC Amount (as per bank LC) is blank or zero'.
  ENDIF.

  IF ls_trn_h-lctype <> 'U' AND ls_trn_h-lctype <> 'S'.
    lc_error 'LCTYPE' '40A Type of LC must be U (Usance) or S (Sight)'.
  ENDIF.
  IF ls_trn_h-lctype = 'U' AND ls_db-zzusnc_days IS INITIAL.
    lc_error 'ZZUSNC_DAYS' 'Usance Period (days) is mandatory for a Usance LC'.
  ENDIF.

  IF ls_db-credit_mode IS NOT INITIAL AND ls_db-credit_mode NA '1234'.
    lc_error 'CREDIT_MODE' 'Credit Mode must be 1 / 2 / 3 / 4'.
  ENDIF.
  IF ls_trn_h-partship IS NOT INITIAL
 AND ls_trn_h-partship <> 'A' AND ls_trn_h-partship <> 'NA'.
    lc_error 'PARTSHIP' '43P Partial Shipment must be A or NA'.
  ENDIF.
  IF ls_trn_h-tranship IS NOT INITIAL
 AND ls_trn_h-tranship <> 'A' AND ls_trn_h-tranship <> 'NA'.
    lc_error 'TRANSHIP' '43T Transshipment must be A or NA'.
  ENDIF.

* ---- GST : Domestic only, CGST+SGST or IGST (same as dialog) ----
  IF ls_db-lc_category = 'FRGN'.
    IF ls_db-cgst IS NOT INITIAL OR ls_db-igst IS NOT INITIAL.
      PERFORM add_log USING 'LC FILE' lv_row lv_key 'CGST' c_warn
                            'GST is not used for a Foreign LC - ignored'.
    ENDIF.
    CLEAR: ls_db-cgst, ls_db-sgst, ls_db-igst.
  ELSE.
    IF ls_db-cgst IS NOT INITIAL AND ls_db-igst IS NOT INITIAL.
      lc_error 'IGST' 'Give either CGST or IGST, not both'.
    ENDIF.
    ls_db-sgst = ls_db-cgst.                           "SGST always = CGST
  ENDIF.

* ---- defaults, same as dialog PBO ----
  IF ls_db-confirm_inst IS INITIAL.
    ls_db-confirm_inst = 'WITHOUT'.
  ENDIF.
  IF ls_db-nature_of_lc IS INITIAL.
    ls_db-nature_of_lc = 'IREV'.
  ENDIF.
  IF ls_db-deferred_payment IS INITIAL.
    ls_db-deferred_payment = 'NA'.
  ENDIF.

* ---- SWIFT text fields : needed later for an Amendment SEND ----
  CLEAR lv_miss.
  DEFINE chk_txt.
    IF &1 IS INITIAL.
      lv_miss = COND #( WHEN lv_miss IS INITIAL THEN &2 ELSE |{ lv_miss }, { &2 }| ).
    ENDIF.
  END-OF-DEFINITION.
  chk_txt ls_db-place_of_expiry `31D`.
  chk_txt ls_db-shimpent_from   `44A`.
  chk_txt ls_db-shimpent_to     `44B`.
  chk_txt ls_db-applicant       `50`.
  chk_txt ls_db-beneficiary     `59`.
  chk_txt ls_db-consignee       `Consignee`.
  chk_txt ls_db-desc_of_goods   `45A`.
  chk_txt lv_46a                `46A`.
  chk_txt lv_47a                `47A`.
  chk_txt ls_db-charges         `71B`.
  chk_txt ls_db-doc_present     `48`.
  chk_txt ls_db-credit_mode     `Credit Mode`.
  chk_txt ls_trn_h-partship     `43P`.
  chk_txt ls_trn_h-tranship     `43T`.
  IF ls_trn_h-lctype = 'U'.
    chk_txt ls_db-usance_drafts `42C`.
  ENDIF.
  IF lv_miss IS NOT INITIAL.
    lv_txt = |Blank: { lv_miss } - LC loaded, fill these before any Amendment|.
    PERFORM add_log USING 'LC FILE' lv_row lv_key space c_warn lv_txt.
  ENDIF.

* =================================================================
* STEP 6 : house bank
* =================================================================
  IF ls_db-hbkid IS INITIAL.
    lc_error 'HBKID' 'House Bank is mandatory'.
  ENDIF.
  CLEAR lv_cnt.
  SELECT COUNT(*) FROM t012 INTO lv_cnt
    WHERE bukrs = ls_db-bukrs
      AND hbkid = ls_db-hbkid.
  IF lv_cnt = 0.
    lc_error ls_db-hbkid 'House Bank does not exist for this Company Code (T012)'.
  ENDIF.
  CLEAR lt_hkt.
  SELECT hktid FROM t012k INTO TABLE lt_hkt
    WHERE bukrs = ls_db-bukrs
      AND hbkid = ls_db-hbkid.
  IF lines( lt_hkt ) = 1.                              "same as dialog GET_BANKNM
    READ TABLE lt_hkt INTO ls_db-hktid INDEX 1.
  ENDIF.
  IF ls_db-acctyp IS INITIAL.
    PERFORM add_log USING 'LC FILE' lv_row lv_key 'ACCTYP' c_warn
                          'CC Account No. blank - needed in the bank letter of an Amendment'.
  ENDIF.

* =================================================================
* STEP 7 : Closed LC - LCCLOSE given -> closure checks (same as dialog)
* =================================================================
  IF ls_db-lcclose IS NOT INITIAL.
    IF ls_db-lcclose < ls_db-lcdocdt.
      lc_error 'LCCLOSE' 'LC Close Date cannot be earlier than the External LC Date'.
    ENDIF.
    IF ls_db-lcclose > sy-datum.
      lc_error 'LCCLOSE' 'LC Close Date cannot be a future date for a Closed LC'.
    ENDIF.
    IF ls_db-lcreason IS INITIAL.
      lc_error 'LCREASON' 'Close Reason is mandatory for a Closed LC'.
    ENDIF.
    IF ls_db-lcreason NA 'NECBO' OR strlen( ls_db-lcreason ) > 1.
      lc_error 'LCREASON' 'Close Reason must be N / E / C / B / O'.
    ENDIF.
    IF ls_db-lcreason = 'O' AND ls_db-lcothrsn IS INITIAL.
      lc_error 'LCOTHRSN' 'Other Close Reason is mandatory when Close Reason = O'.
    ENDIF.
  ELSE.
    IF ls_db-lcreason IS NOT INITIAL OR ls_db-lcothrsn IS NOT INITIAL.
      PERFORM add_log USING 'LC FILE' lv_row lv_key 'LCREASON' c_warn
                            'Close Reason given without LC Close Date - ignored, LC loaded as Live'.
      CLEAR: ls_db-lcreason, ls_db-lcothrsn.
    ENDIF.
  ENDIF.

* =================================================================
* STEP 8 : DERIVED FIELDS (same logic as the dialog)
* =================================================================
  IF ls_db-lcclose IS NOT INITIAL.
    ls_db-lc_status  = c_complete.
    ls_db-lc_zzverty = 'C'.                            "same as dialog Closure
  ELSE.
    ls_db-lc_status  = c_live.
    CLEAR ls_db-lc_zzverty.
  ENDIF.
  ls_db-status        = 'X'.
  ls_db-versb         = '00'.
  ls_db-rel_seq       = c_fin_lvl.
  ls_db-nxt_seq       = c_fin_lvl.
  ls_db-zzpostfin_clr = 'X'.

* amounts - same chain as CALC_LC_REAL_UTIL
  IF ls_db-amt_of_material IS INITIAL.
    ls_db-amt_of_material = lv_sum_lc.
  ENDIF.
  ls_db-amt_of_lc  = ls_db-lcbnkamt.
  ls_db-lcrealamt  = ls_db-lcbnkamt + ( ls_db-lcbnkamt * ls_trn_h-tolerance / 100 ).
  IF ls_db-waers IS INITIAL OR ls_db-waers = c_loc_waers.
    ls_db-utilamnt = ls_db-lcrealamt.
  ELSE.
    ls_db-utilamnt = ls_db-lcrealamt * ls_db-wkurs.
  ENDIF.
  ls_db-po_balance       = lv_pobal.
  ls_db-latest_ship_date = ls_trn_h-lastship.
  READ TABLE lt_po INTO ls_po INDEX 1.
  ls_db-ebeln = ls_po-trn-ebeln.

* 46A / 47A - header field = first line of the long text (as dialog)
  DEFINE first_line.
    REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>cr_lf   IN &1 WITH ` `.
    REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>newline IN &1 WITH ` `.
    CONDENSE &1.
    CLEAR: lv_first, lt_wrap.
    IF &1 IS NOT INITIAL.
      PERFORM text_wrap USING &1 132 CHANGING lt_wrap.
      READ TABLE lt_wrap INTO lv_first INDEX 1.
    ENDIF.
    &2 = lv_first.
  END-OF-DEFINITION.
  first_line lv_46a ls_db-addi_cond1.
  first_line lv_47a ls_db-addi_cond2.

* requested by / on, LC date
  IF ls_db-zzreqby IS NOT INITIAL.
    TRANSLATE ls_db-zzreqby TO UPPER CASE.
    CLEAR lv_uname.
    SELECT SINGLE bname FROM usr02 INTO lv_uname WHERE bname = ls_db-zzreqby.
    IF sy-subrc <> 0.
      PERFORM add_log USING 'LC FILE' lv_row lv_key 'ZZREQBY' c_warn
                            'Requested By user not found in SAP - your user ID used instead'.
      ls_db-zzreqby = sy-uname.
    ENDIF.
  ELSE.
    ls_db-zzreqby = sy-uname.
  ENDIF.
  IF ls_db-zzreqdt IS INITIAL OR ls_db-zzreqdt > ls_db-lcdocdt.
    ls_db-zzreqdt = ls_db-lcdocdt.                     "LC Date cannot be after the bank LC date
  ENDIF.
  ls_db-lcintdt = ls_db-zzreqdt.
  ls_db-ernam   = ls_db-zzreqby.

* ---- bank utilisation (Live only, same as GET_LC_REMAINING_BALANCE) ----
  IF ls_db-lc_status = c_live.
    ls_bank-bukrs  = ls_db-bukrs.
    ls_bank-hbkid  = ls_db-hbkid.
    ls_bank-amount = ls_db-utilamnt.
    COLLECT ls_bank INTO gt_bank.
  ENDIF.

  ls_good-key     = pv_ext.
  ls_good-lcdocno = ls_db-lcdocno.
  ls_good-status  = ls_db-lc_status.

* =================================================================
* TEST RUN - no number is drawn, nothing saved
* =================================================================
  IF p_test = 'X'.
    lv_txt = |OK - new LC no. on update. FY { ls_db-gjahr } POs { lines( lt_po ) } { ls_db-waers } LC Real Value { ls_db-lcrealamt DECIMALS = 2 } INR { ls_db-utilamnt DECIMALS = 2 }|.
    IF ls_db-lc_status = c_complete.
      lv_txt = |{ lv_txt } - CLOSED on { ls_db-lcclose DATE = USER }|.
    ENDIF.
    PERFORM add_log USING 'LC FILE' lv_row lv_key space c_ok lv_txt.
    APPEND ls_good TO gt_good.
    PERFORM add_po_use TABLES lt_po.
    RETURN.
  ENDIF.

* =================================================================
* UPDATE RUN
* =================================================================
  CLEAR lv_new.
  CALL FUNCTION 'NUMBER_GET_NEXT'
    EXPORTING
      nr_range_nr = lv_nr
      object      = c_nr_obj
      subobject   = ls_db-bukrs
    IMPORTING
      number      = lv_new
    EXCEPTIONS
      OTHERS      = 8.
  IF sy-subrc <> 0 OR lv_new IS INITIAL.
    lc_error c_nr_obj 'Number range failed - LC not created'.
  ENDIF.
  ls_db-lcintnum = lv_new.

  INSERT zicg_ta_mmlcappl FROM ls_db.
  IF sy-subrc <> 0.
    ROLLBACK WORK.
    lc_error lv_new 'INSERT into ZICG_TA_MMLCAPPL failed'.
  ENDIF.

  LOOP AT lt_po INTO ls_po.
    ls_po-trn-bukrs    = ls_db-bukrs.
    ls_po-trn-lcintnum = ls_db-lcintnum.
    ls_po-trn-gjahr    = ls_db-gjahr.
    INSERT zicg_ta_lcap_trn FROM ls_po-trn.
    IF sy-subrc <> 0.
      lv_err = 'X'.
      EXIT.
    ENDIF.
  ENDLOOP.
  IF lv_err = 'X'.
    ROLLBACK WORK.
    lc_error ls_po-trn-ebeln 'INSERT into ZICG_TA_LCAP_TRN failed - LC not created'.
  ENDIF.

  ls_hist-lcintnum = ls_db-lcintnum.
  ls_hist-rel_seq  = c_fin_lvl.
  ls_hist-status   = ls_db-lc_status.
  ls_hist-ernam    = sy-uname.
  ls_hist-erdat    = sy-datum.
  ls_hist-erzet    = sy-uzeit.
  INSERT zlc_rel_hist FROM ls_hist.
  IF sy-subrc <> 0.
    PERFORM add_log USING 'LC FILE' lv_row lv_key ls_db-lcintnum c_warn
                          'LC created but release history row could not be written'.
  ENDIF.

  IF lv_46a IS NOT INITIAL.
    PERFORM save_long_text USING ls_db-lcintnum c_txt_46a lv_46a CHANGING lv_ok.
    IF lv_ok IS INITIAL.
      PERFORM add_log USING 'LC FILE' lv_row lv_key ls_db-lcintnum c_warn
                            'LC created but 46A long text could not be saved'.
    ENDIF.
  ENDIF.
  IF lv_47a IS NOT INITIAL.
    PERFORM save_long_text USING ls_db-lcintnum c_txt_47a lv_47a CHANGING lv_ok.
    IF lv_ok IS INITIAL.
      PERFORM add_log USING 'LC FILE' lv_row lv_key ls_db-lcintnum c_warn
                            'LC created but 47A long text could not be saved'.
    ENDIF.
  ENDIF.

  COMMIT WORK.

  lv_txt = |LC created: { ls_db-lcintnum } FY { ls_db-gjahr } POs { lines( lt_po ) } { ls_db-waers } LC Real Value { ls_db-lcrealamt DECIMALS = 2 } INR { ls_db-utilamnt DECIMALS = 2 }|.
  IF ls_db-lc_status = c_complete.
    lv_txt = |{ lv_txt } - CLOSED on { ls_db-lcclose DATE = USER }|.
  ENDIF.
  PERFORM add_log USING 'LC FILE' lv_row lv_key ls_db-lcintnum c_ok lv_txt.

  ls_good-lcintnum = ls_db-lcintnum.
  APPEND ls_good TO gt_good.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  GET_PO_USED
*&      PO amount already used by active LCs in SAP (STATUS = X, any
*&      version) + by LCs of this file in this run.
*&      Same rule as dialog GET_PO_AVAILABLE_BALANCE.
*&---------------------------------------------------------------------*
FORM get_po_used USING    pv_ebeln TYPE ekko-ebeln
                 CHANGING pc_used  TYPE p.

  TYPES: BEGIN OF lty_u,
           bukrs    TYPE zicg_ta_lcap_trn-bukrs,
           lcintnum TYPE zicg_ta_lcap_trn-lcintnum,
           gjahr    TYPE zicg_ta_lcap_trn-gjahr,
           lcamt    TYPE zicg_ta_lcap_trn-lcamt,
         END OF lty_u.

  DATA: lt_u   TYPE STANDARD TABLE OF lty_u,
        ls_u   TYPE lty_u,
        ls_use TYPE ty_po_use,
        lv_cnt TYPE i.

  CLEAR pc_used.

  SELECT bukrs lcintnum gjahr lcamt FROM zicg_ta_lcap_trn INTO TABLE lt_u
    WHERE ebeln = pv_ebeln.

  LOOP AT lt_u INTO ls_u.
    CLEAR lv_cnt.
    SELECT COUNT(*) FROM zicg_ta_mmlcappl INTO lv_cnt
      WHERE lcintnum = ls_u-lcintnum
        AND bukrs    = ls_u-bukrs
        AND gjahr    = ls_u-gjahr
        AND status   = 'X'.
    IF lv_cnt > 0.
      pc_used = pc_used + ls_u-lcamt.
    ENDIF.
  ENDLOOP.

* test run : LCs of this file are not in SAP yet
  IF p_test = 'X'.
    READ TABLE gt_po_use INTO ls_use WITH KEY ebeln = pv_ebeln.
    IF sy-subrc = 0.
      pc_used = pc_used + ls_use-amount.
    ENDIF.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  ADD_PO_USE   (test run: PO amount taken by this file)
*&---------------------------------------------------------------------*
FORM add_po_use TABLES pt_po.

  DATA ls_use TYPE ty_po_use.
  FIELD-SYMBOLS: <ls_po>  TYPE any,
                 <ls_trn> TYPE zicg_ta_lcap_trn.

  LOOP AT pt_po ASSIGNING <ls_po>.
    ASSIGN COMPONENT 'TRN' OF STRUCTURE <ls_po> TO <ls_trn>.
    CHECK sy-subrc = 0.
    CLEAR ls_use.
    ls_use-ebeln  = <ls_trn>-ebeln.
    ls_use-amount = <ls_trn>-lcamt.
    COLLECT ls_use INTO gt_po_use.
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  CHECK_REL_STRG  (same order as FETCH_MIN_MAX_REL_LEVEL_LC)
*&---------------------------------------------------------------------*
FORM check_rel_strg USING    ps_db TYPE zicg_ta_mmlcappl
                    CHANGING pc_ok TYPE c.

  DATA lv_cnt TYPE i.

  CLEAR: pc_ok, lv_cnt.

  SELECT COUNT(*) FROM zlc_rel_strg INTO lv_cnt
    WHERE process  = 'LC'
      AND bukrs    = ps_db-bukrs
      AND vertical = ps_db-vertical.

  IF lv_cnt = 0 AND ps_db-vertical IS NOT INITIAL.
    SELECT COUNT(*) FROM zlc_rel_strg INTO lv_cnt
      WHERE process  = 'LC'
        AND bukrs    = space
        AND vertical = ps_db-vertical.
  ENDIF.

  IF lv_cnt = 0.
    SELECT COUNT(*) FROM zlc_rel_strg INTO lv_cnt
      WHERE process  = 'LC'
        AND bukrs    = ps_db-bukrs
        AND vertical = space.
  ENDIF.

  IF lv_cnt > 0.
    pc_ok = 'X'.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  SAVE_LONG_TEXT  - same as dialog EDIT_LC_LONG_TEXT
*&      ZLC / Z46A or Z47A / <LC No> / logon language
*&---------------------------------------------------------------------*
FORM save_long_text USING    pv_lcno TYPE zicg_ta_mmlcappl-lcintnum
                             pv_id   TYPE thead-tdid
                             pv_text TYPE string
                    CHANGING pc_ok   TYPE c.

  DATA: ls_head  TYPE thead,
        lt_lines TYPE STANDARD TABLE OF tline,
        ls_line  TYPE tline,
        lt_wrap  TYPE string_table,
        lv_l     TYPE string.

  CLEAR pc_ok.
  CHECK pv_text IS NOT INITIAL.

  ls_head-tdobject   = c_txt_obj.
  ls_head-tdid       = pv_id.
  ls_head-tdname     = pv_lcno.
  ls_head-tdspras    = sy-langu.
  ls_head-tdlinesize = 132.
  ls_head-tdform     = 'SYSTEM'.

  PERFORM text_wrap USING pv_text 132 CHANGING lt_wrap.
  LOOP AT lt_wrap INTO lv_l.
    CLEAR ls_line.
    IF sy-tabix = 1.
      ls_line-tdformat = '*'.          "paragraph start, rest = continuous
    ENDIF.
    ls_line-tdline = lv_l.
    APPEND ls_line TO lt_lines.
  ENDLOOP.

  CALL FUNCTION 'SAVE_TEXT'
    EXPORTING
      client          = sy-mandt
      header          = ls_head
      savemode_direct = 'X'
    TABLES
      lines           = lt_lines
    EXCEPTIONS
      OTHERS          = 5.

  IF sy-subrc = 0.
    pc_ok = 'X'.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  TEXT_WRAP - word wrap, same as BG WORK_WRAP
*&---------------------------------------------------------------------*
FORM text_wrap USING    iv_text  TYPE string
                        iv_width TYPE i
               CHANGING ct_lines TYPE string_table.

  DATA: lt_words TYPE string_table,
        lv_word  TYPE string,
        lv_line  TYPE string,
        lv_try   TYPE string.

  CLEAR ct_lines.
  SPLIT iv_text AT space INTO TABLE lt_words.

  LOOP AT lt_words INTO lv_word.
    CHECK lv_word IS NOT INITIAL.
    WHILE strlen( lv_word ) GT iv_width.
      IF lv_line IS NOT INITIAL.
        APPEND lv_line TO ct_lines.
        CLEAR lv_line.
      ENDIF.
      lv_try = substring( val = lv_word len = iv_width ).
      APPEND lv_try TO ct_lines.
      lv_word = substring( val = lv_word off = iv_width ).
    ENDWHILE.
    IF lv_line IS INITIAL.
      lv_line = lv_word.
    ELSE.
      lv_try = |{ lv_line } { lv_word }|.
      IF strlen( lv_try ) GT iv_width.
        APPEND lv_line TO ct_lines.
        lv_line = lv_word.
      ELSE.
        lv_line = lv_try.
      ENDIF.
    ENDIF.
  ENDLOOP.

  IF lv_line IS NOT INITIAL.
    APPEND lv_line TO ct_lines.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  SCAN_ATTACHMENT_FOLDER   (step 1 - read file names)
*&      <Key>_<DocType>.<ext>   Key = External LC No ('/' -> '-')
*&                                    or the 10-digit SAP LC number.
*&      Split is done on the LAST '_' so a key may itself contain '_'.
*&---------------------------------------------------------------------*
FORM scan_attachment_folder.

  DATA: lt_files  TYPE STANDARD TABLE OF file_info,
        ls_file   TYPE file_info,
        lv_count  TYPE i,
        lv_dir    TYPE string,
        lv_sep    TYPE c LENGTH 1 VALUE '\',
        lv_name   TYPE string,
        lv_stem   TYPE string,
        lv_ext    TYPE string,
        lv_lcpart TYPE string,
        lv_tail   TYPE string,
        lv_type   TYPE c LENGTH 2,
        lv_seq    TYPE i,
        ls_att    TYPE ty_f_att,
        lv_msg    TYPE string,
        lv_exists TYPE abap_bool.

  CLEAR gt_f_att.
  CHECK p_attdir IS NOT INITIAL.

  lv_dir = p_attdir.
  IF lv_dir CA '\'.
    lv_sep = '\'.
  ELSE.
    lv_sep = '/'.
  ENDIF.

  WHILE strlen( lv_dir ) > 0
    AND substring( val = lv_dir off = strlen( lv_dir ) - 1 len = 1 ) = lv_sep.
    lv_dir = substring( val = lv_dir off = 0 len = strlen( lv_dir ) - 1 ).
  ENDWHILE.

  CLEAR lv_exists.
  CALL METHOD cl_gui_frontend_services=>directory_exist
    EXPORTING
      directory            = lv_dir
    RECEIVING
      result               = lv_exists
    EXCEPTIONS
      cntl_error           = 1
      error_no_gui         = 2
      wrong_parameter      = 3
      not_supported_by_gui = 4
      OTHERS               = 5.

  IF sy-subrc <> 0 OR lv_exists = abap_false.
    PERFORM add_log USING 'ATTACH FOLDER' 0 space space c_err
                          'Attachment folder not found - check the path'.
    RETURN.
  ENDIF.

  CALL METHOD cl_gui_frontend_services=>directory_list_files
    EXPORTING
      directory                   = lv_dir
      files_only                  = 'X'
    CHANGING
      file_table                  = lt_files
      count                       = lv_count
    EXCEPTIONS
      cntl_error                  = 1
      directory_list_files_failed = 2
      wrong_parameter             = 3
      error_no_gui                = 4
      not_supported_by_gui        = 5
      OTHERS                      = 6.

  IF sy-subrc <> 0.
    PERFORM add_log USING 'ATTACH FOLDER' 0 space space c_err
                          'Folder could not be read - check authorisation / path'.
    RETURN.
  ENDIF.

  IF lv_count = 0.
    PERFORM add_log USING 'ATTACH FOLDER' 0 space space c_warn
                          'Attachment folder is empty - nothing to load'.
    RETURN.
  ENDIF.

  LOOP AT lt_files INTO ls_file.

    lv_seq  = lv_seq + 1.
    lv_name = ls_file-filename.
    CONDENSE lv_name.
    CHECK lv_name IS NOT INITIAL.

    CLEAR: lv_stem, lv_ext, lv_lcpart, lv_tail, lv_type, ls_att.

*   ---- extension : after the LAST dot ----
    FIND REGEX '^(.*)\.([^.]*)$' IN lv_name SUBMATCHES lv_stem lv_ext.
    IF sy-subrc <> 0.
      lv_stem = lv_name.
    ENDIF.

*   ---- key / type : split at the LAST underscore ----
    FIND REGEX '^(.*)_([^_]+)$' IN lv_stem SUBMATCHES lv_lcpart lv_tail.
    IF sy-subrc <> 0 OR lv_lcpart IS INITIAL.
      lv_msg = |Name does not follow <External LC No>_<Type> - { lv_name }|.
      PERFORM add_log USING 'ATTACHMENT' lv_seq space space c_warn lv_msg.
      CONTINUE.
    ENDIF.

    TRANSLATE lv_tail TO UPPER CASE.
    IF strlen( lv_tail ) < 2.
      lv_msg = |Document type must be 2 characters - { lv_name }|.
      PERFORM add_log USING 'ATTACHMENT' lv_seq lv_lcpart space c_warn lv_msg.
      CONTINUE.
    ENDIF.
    lv_type = lv_tail(2).

    IF lv_type <> c_doc_po AND lv_type <> c_doc_pi AND lv_type <> c_doc_ex
   AND lv_type <> c_doc_od AND lv_type <> c_doc_al AND lv_type <> c_doc_bc.
      lv_msg = |Unknown document type { lv_type } - use PO / PI / EX / OD / AL / BC : { lv_name }|.
      PERFORM add_log USING 'ATTACHMENT' lv_seq lv_lcpart lv_type c_warn lv_msg.
      CONTINUE.
    ENDIF.

    PERFORM norm_key USING lv_lcpart CHANGING ls_att-key.
    ls_att-doc_type  = lv_type.
    ls_att-file_name = lv_name.
    TRANSLATE ls_att-file_name TO UPPER CASE.            "same as dialog upload
    CONCATENATE lv_dir lv_sep lv_name INTO ls_att-fullpath.
    ls_att-seq       = lv_seq.
    APPEND ls_att TO gt_f_att.

  ENDLOOP.

  SORT gt_f_att BY key doc_type file_name.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  PROCESS_ATTACHMENTS   (step 2 - match and load)
*&      Key -> LC : 1. External LC No in SAP (active LC, STATUS = X)
*&                  2. 10-digit SAP LC number
*&                  3. test run only : LC from the LC file of this run
*&      RECORD_KEY = LC no (10) + 4-digit running no (same as dialog).
*&      The matching document checkbox is ticked on the latest version.
*&---------------------------------------------------------------------*
FORM process_attachments.

  TYPES: BEGIN OF lty_map,
           key      TYPE string,
           lcintnum TYPE zicg_ta_mmlcappl-lcintnum,
         END OF lty_map,
         BEGIN OF lty_db,
           lcintnum TYPE zicg_ta_mmlcappl-lcintnum,
           lcdocno  TYPE zicg_ta_mmlcappl-lcdocno,
         END OF lty_db.

  DATA: lt_map   TYPE SORTED TABLE OF lty_map WITH NON-UNIQUE KEY key,
        ls_map   TYPE lty_map,
        lt_db    TYPE STANDARD TABLE OF lty_db,
        ls_db    TYPE lty_db,
        ls_good  TYPE ty_good,
        ls_attlc TYPE ty_attlc,
        ls_f     TYPE ty_f_att,
        ls_attch TYPE zicg_ta_lcattach,
        lt_bin   TYPE STANDARD TABLE OF solix,
        lt_tick  TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line,
        lt_keys  TYPE STANDARD TABLE OF zicg_ta_lcattach-record_key,
        lv_rkey  TYPE zicg_ta_lcattach-record_key,
        lv_suf   TYPE string,
        lv_n     TYPE i,
        lv_tkey  TYPE string,
        lv_set   TYPE string,
        lv_fld   TYPE string,
        lv_desc  TYPE string,
        lv_len   TYPE i,
        lv_xstr  TYPE xstring,
        lv_cnt   TYPE i,
        lv_seq   TYPE i,
        lv_seq_c TYPE n LENGTH 4,
        lv_row   TYPE i,
        lv_txt   TYPE string,
        lv_path  TYPE string,
        lv_like  TYPE string,
        lv_lcno  TYPE zicg_ta_mmlcappl-lcintnum,
        lv_sapno TYPE zicg_ta_mmlcappl-lcintnum,
        lv_gjahr TYPE zicg_ta_mmlcappl-gjahr,
        lv_versb TYPE zicg_ta_mmlcappl-versb,
        lv_new   TYPE c,
        lv_hits  TYPE i.

  FIELD-SYMBOLS <lv_any> TYPE any.

  CHECK gt_f_att IS NOT INITIAL.

* ---- External LC No -> SAP LC number, once for the whole run ----
  SELECT lcintnum lcdocno FROM zicg_ta_mmlcappl INTO TABLE lt_db
    WHERE bukrs    = p_bukrs
      AND lcdocno <> space
      AND status   = 'X'.
  SORT lt_db BY lcintnum lcdocno.
  DELETE ADJACENT DUPLICATES FROM lt_db COMPARING lcintnum lcdocno.
  LOOP AT lt_db INTO ls_db.
    CLEAR ls_map.
    PERFORM norm_key USING ls_db-lcdocno CHANGING ls_map-key.
    ls_map-lcintnum = ls_db-lcintnum.
    INSERT ls_map INTO TABLE lt_map.
  ENDLOOP.

  LOOP AT gt_f_att INTO ls_f.
    lv_row = ls_f-seq.
    CLEAR: lv_lcno, lv_versb, lv_gjahr, lv_new, lv_hits.

*   =================================================================
*   1. find the LC
*   =================================================================
    LOOP AT lt_map INTO ls_map WHERE key = ls_f-key.
      IF ls_map-lcintnum <> lv_lcno.
        lv_hits = lv_hits + 1.
        lv_lcno = ls_map-lcintnum.
      ENDIF.
    ENDLOOP.

    IF lv_hits > 1.
      lv_txt = |External LC No. matches more than one LC in SAP - use the SAP LC number in the file name : { ls_f-file_name }|.
      PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-key ls_f-doc_type c_err lv_txt.
      CONTINUE.
    ENDIF.

    IF lv_lcno IS INITIAL AND ls_f-key CO '0123456789' AND strlen( ls_f-key ) <= 10.
      lv_sapno = ls_f-key.
      PERFORM alpha_in CHANGING lv_sapno.
      CLEAR lv_cnt.
      SELECT COUNT(*) FROM zicg_ta_mmlcappl INTO lv_cnt
        WHERE lcintnum = lv_sapno
          AND bukrs    = p_bukrs
          AND status   = 'X'.
      IF lv_cnt > 0.
        lv_lcno = lv_sapno.
      ENDIF.
    ENDIF.

    IF lv_lcno IS INITIAL.
*     test run : LC of the LC file - not in SAP yet
      READ TABLE gt_good INTO ls_good WITH KEY key = ls_f-key BINARY SEARCH.
      IF sy-subrc = 0 AND p_test = 'X'.
        lv_new = 'X'.
      ELSE.
        lv_txt = |No LC found for { ls_f-key } (External LC No / SAP LC No) - { ls_f-file_name } not loaded|.
        PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-key ls_f-doc_type c_err lv_txt.
        CONTINUE.
      ENDIF.
    ENDIF.

    IF lv_new IS INITIAL.
      SELECT gjahr versb UP TO 1 ROWS FROM zicg_ta_mmlcappl INTO (lv_gjahr, lv_versb)
        WHERE lcintnum = lv_lcno
          AND bukrs    = p_bukrs
          AND status   = 'X'
        ORDER BY versb DESCENDING.
      ENDSELECT.

*     ---- already attached? (re-run safety) ----
      CONCATENATE lv_lcno '%' INTO lv_like.
      CLEAR lv_cnt.
      SELECT COUNT(*) FROM zicg_ta_lcattach INTO lv_cnt
        WHERE record_key LIKE lv_like
          AND file_name  = ls_f-file_name
          AND del        = space.
      IF lv_cnt > 0.
        lv_txt = |Already attached to LC { lv_lcno } - { ls_f-file_name } skipped|.
        PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-key lv_lcno c_warn lv_txt.
        CONTINUE.
      ENDIF.
    ENDIF.

*   =================================================================
*   2. read the file (also in test run - catches corrupt / locked files)
*   =================================================================
    CLEAR: lt_bin, lv_len, lv_xstr.
    lv_path = ls_f-fullpath.

    CALL METHOD cl_gui_frontend_services=>gui_upload
      EXPORTING
        filename   = lv_path
        filetype   = 'BIN'
      IMPORTING
        filelength = lv_len
      CHANGING
        data_tab   = lt_bin
      EXCEPTIONS
        OTHERS     = 19.

    IF sy-subrc <> 0 OR lv_len = 0.
      lv_txt = |File could not be read or is empty - { ls_f-file_name }|.
      PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-key ls_f-doc_type c_err lv_txt.
      CONTINUE.
    ENDIF.

    CALL FUNCTION 'SCMS_BINARY_TO_XSTRING'
      EXPORTING
        input_length = lv_len
      IMPORTING
        buffer       = lv_xstr
      TABLES
        binary_tab   = lt_bin
      EXCEPTIONS
        failed       = 1
        OTHERS       = 2.

    IF sy-subrc <> 0 OR lv_xstr IS INITIAL.
      lv_txt = |Binary conversion failed - { ls_f-file_name }|.
      PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-key ls_f-doc_type c_err lv_txt.
      CONTINUE.
    ENDIF.

    READ TABLE gt_attlc WITH KEY key = ls_f-key lcintnum = lv_lcno TRANSPORTING NO FIELDS.
    IF sy-subrc <> 0.
      ls_attlc-key      = ls_f-key.
      ls_attlc-lcintnum = lv_lcno.
      APPEND ls_attlc TO gt_attlc.
    ENDIF.

*   =================================================================
*   3. TEST RUN stops here
*   =================================================================
    IF p_test = 'X'.
      IF lv_new = 'X'.
        lv_txt = |OK - will attach to the new LC ({ ls_f-doc_type }) { ls_f-file_name }|.
      ELSE.
        lv_txt = |OK - will attach to LC { lv_lcno } ({ ls_f-doc_type }) { ls_f-file_name }|.
      ENDIF.
      PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-key lv_lcno c_ok lv_txt.
      CONTINUE.
    ENDIF.

*   =================================================================
*   4. insert - running no = MAX + 1 (same as dialog GET_NEXT_ATTACH_SEQ)
*   =================================================================
    CONCATENATE lv_lcno '%' INTO lv_like.
    CLEAR: lt_keys, lv_seq.
    SELECT record_key FROM zicg_ta_lcattach INTO TABLE lt_keys
      WHERE record_key LIKE lv_like.
    LOOP AT lt_keys INTO lv_rkey.
      CHECK strlen( lv_rkey ) > 10.
      lv_suf = lv_rkey+10.
      CONDENSE lv_suf NO-GAPS.
      CHECK lv_suf IS NOT INITIAL AND lv_suf CO '0123456789'.
      lv_n = lv_suf.
      IF lv_n > lv_seq.
        lv_seq = lv_n.
      ENDIF.
    ENDLOOP.
    lv_seq   = lv_seq + 1.
    lv_seq_c = lv_seq.

    CLEAR ls_attch.
    ls_attch-record_key   = lv_lcno && lv_seq_c.
    ls_attch-versb        = lv_versb.
    ls_attch-file_name    = ls_f-file_name.
    ls_attch-file_content = lv_xstr.
    IF ls_f-doc_type = c_doc_ex.
      ls_attch-doc_type = c_doc_ex.                      "bank LC copy, same as dialog Accept stage
    ENDIF.
*   creation fields, only if the table has them
    ASSIGN COMPONENT 'ERNAM' OF STRUCTURE ls_attch TO <lv_any>.
    IF sy-subrc = 0. <lv_any> = sy-uname. ENDIF.
    ASSIGN COMPONENT 'ERDAT' OF STRUCTURE ls_attch TO <lv_any>.
    IF sy-subrc = 0. <lv_any> = sy-datum. ENDIF.
    ASSIGN COMPONENT 'ERZET' OF STRUCTURE ls_attch TO <lv_any>.
    IF sy-subrc = 0. <lv_any> = sy-uzeit. ENDIF.

    INSERT zicg_ta_lcattach FROM ls_attch.
    IF sy-subrc <> 0.
      ROLLBACK WORK.
      lv_txt = |INSERT into ZICG_TA_LCATTACH failed - { ls_f-file_name }|.
      PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-key lv_lcno c_err lv_txt.
      CONTINUE.
    ENDIF.

*   ---- matching checkbox on the latest version (once per LC per type) ----
    CASE ls_f-doc_type.
      WHEN c_doc_po. lv_fld = `PO_COPY`.     lv_desc = `Purchase Order Copy`.
      WHEN c_doc_pi. lv_fld = `PI_COPY`.     lv_desc = `Proforma Invoice`.
      WHEN c_doc_ex. lv_fld = `ZZEXTLCCOPY`. lv_desc = `Bank LC Copy`.
      WHEN c_doc_od. lv_fld = `ZZOTHDOC`.    lv_desc = `Other Document`.
      WHEN c_doc_al. lv_fld = `ZZAMENDLTR`.  lv_desc = `Amendment Letter`.
      WHEN c_doc_bc. lv_fld = `ZZBANKCLOSE`. lv_desc = `Bank Closure Confirmation`.
    ENDCASE.

    lv_tkey = lv_lcno && ls_f-doc_type.
    READ TABLE lt_tick WITH TABLE KEY table_line = lv_tkey TRANSPORTING NO FIELDS.
    IF sy-subrc <> 0.
      INSERT lv_tkey INTO TABLE lt_tick.
      lv_set = |{ lv_fld } = 'X'|.
      UPDATE zicg_ta_mmlcappl SET (lv_set)
        WHERE lcintnum = lv_lcno
          AND bukrs    = p_bukrs
          AND gjahr    = lv_gjahr
          AND versb    = lv_versb.
    ENDIF.

    COMMIT WORK.

    lv_txt = |Attached to LC { lv_lcno } ({ lv_desc }) { ls_f-file_name }|.
    PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-key lv_lcno c_ok lv_txt.

  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  CHECK_LC_DOCS
*&      Every legacy LC should have PO Copy + Proforma Invoice + Bank LC
*&      Copy, and a Closed LC also the Bank Closure Confirmation.
*&      Checked for LCs of the LC file and LCs that got files now.
*&      Warning only.
*&---------------------------------------------------------------------*
FORM check_lc_docs.

  TYPES: BEGIN OF lty_chk,
           key      TYPE string,
           lcintnum TYPE zicg_ta_mmlcappl-lcintnum,
           status   TYPE zicg_ta_mmlcappl-lc_status,
         END OF lty_chk.

  DATA: lt_chk  TYPE STANDARD TABLE OF lty_chk,
        ls_chk  TYPE lty_chk,
        ls_good TYPE ty_good,
        ls_atl  TYPE ty_attlc,
        lv_po   TYPE c,
        lv_pi   TYPE c,
        lv_ex   TYPE c,
        lv_bc   TYPE c,
        lv_miss TYPE string,
        lv_key  TYPE c LENGTH 30,
        lv_txt  TYPE string.

* ---- LC file loaded, but no folder given -> one reminder line ----
  IF p_attdir IS INITIAL.
    IF gt_good IS NOT INITIAL.
      PERFORM add_log USING 'DOC CHECK' 0 space space c_warn
        'Attachments not loaded yet - load PO Copy, Proforma Invoice and Bank LC Copy for every LC (Round 2)'.
    ENDIF.
    RETURN.
  ENDIF.

  LOOP AT gt_good INTO ls_good.
    ls_chk-key      = ls_good-key.
    ls_chk-lcintnum = ls_good-lcintnum.
    ls_chk-status   = ls_good-status.
    APPEND ls_chk TO lt_chk.
  ENDLOOP.
  LOOP AT gt_attlc INTO ls_atl WHERE lcintnum IS NOT INITIAL.
    READ TABLE lt_chk WITH KEY lcintnum = ls_atl-lcintnum TRANSPORTING NO FIELDS.
    CHECK sy-subrc <> 0.
    CLEAR ls_chk.
    ls_chk-key      = ls_atl-key.
    ls_chk-lcintnum = ls_atl-lcintnum.
    SELECT lc_status UP TO 1 ROWS FROM zicg_ta_mmlcappl INTO ls_chk-status
      WHERE lcintnum = ls_atl-lcintnum
        AND bukrs    = p_bukrs
        AND status   = 'X'
      ORDER BY versb DESCENDING.
    ENDSELECT.
    APPEND ls_chk TO lt_chk.
  ENDLOOP.

  DEFINE add_miss.
    IF &1 IS INITIAL.
      lv_miss = COND #( WHEN lv_miss IS INITIAL THEN &2 ELSE |{ lv_miss } + { &2 }| ).
    ENDIF.
  END-OF-DEFINITION.

  LOOP AT lt_chk INTO ls_chk.

    CLEAR: lv_po, lv_pi, lv_ex, lv_bc, lv_miss.

*   ticks already in SAP (latest version)
    IF ls_chk-lcintnum IS NOT INITIAL.
      SELECT po_copy pi_copy zzextlccopy zzbankclose UP TO 1 ROWS
        FROM zicg_ta_mmlcappl INTO (lv_po, lv_pi, lv_ex, lv_bc)
        WHERE lcintnum = ls_chk-lcintnum
          AND bukrs    = p_bukrs
          AND status   = 'X'
        ORDER BY versb DESCENDING.
      ENDSELECT.
    ENDIF.

*   files in the folder now (test run : not in SAP yet)
    READ TABLE gt_f_att WITH KEY key = ls_chk-key doc_type = c_doc_po
         TRANSPORTING NO FIELDS BINARY SEARCH.
    IF sy-subrc = 0. lv_po = 'X'. ENDIF.
    READ TABLE gt_f_att WITH KEY key = ls_chk-key doc_type = c_doc_pi
         TRANSPORTING NO FIELDS BINARY SEARCH.
    IF sy-subrc = 0. lv_pi = 'X'. ENDIF.
    READ TABLE gt_f_att WITH KEY key = ls_chk-key doc_type = c_doc_ex
         TRANSPORTING NO FIELDS BINARY SEARCH.
    IF sy-subrc = 0. lv_ex = 'X'. ENDIF.
    READ TABLE gt_f_att WITH KEY key = ls_chk-key doc_type = c_doc_bc
         TRANSPORTING NO FIELDS BINARY SEARCH.
    IF sy-subrc = 0. lv_bc = 'X'. ENDIF.

    add_miss lv_po `PO Copy (PO)`.
    add_miss lv_pi `Proforma Invoice (PI)`.
    add_miss lv_ex `Bank LC Copy (EX)`.
    IF ls_chk-status = c_complete.
      add_miss lv_bc `Bank Closure Confirmation (BC)`.
    ENDIF.

    IF lv_miss IS NOT INITIAL.
      lv_key = ls_chk-key.
      lv_txt = |Missing { lv_miss } - please attach|.
      PERFORM add_log USING 'DOC CHECK' 0 lv_key ls_chk-lcintnum c_warn lv_txt.
    ENDIF.

  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  CHECK_BANK_LIMIT
*&      Per house bank touched by the LC file: limit / utilised /
*&      remaining - same rule as dialog GET_LC_REMAINING_BALANCE
*&      (latest version per LC, UTILAMNT in INR).
*&      Test run: the file LCs are added on top of what is in SAP.
*&---------------------------------------------------------------------*
FORM check_bank_limit.

  TYPES: BEGIN OF lty_u,
           lcintnum   TYPE zicg_ta_mmlcappl-lcintnum,
           gjahr      TYPE zicg_ta_mmlcappl-gjahr,
           versb      TYPE zicg_ta_mmlcappl-versb,
           utilamnt   TYPE zicg_ta_mmlcappl-utilamnt,
           lc_status  TYPE zicg_ta_mmlcappl-lc_status,
           lc_zzverty TYPE zicg_ta_mmlcappl-lc_zzverty,
         END OF lty_u.

  DATA: lt_u     TYPE STANDARD TABLE OF lty_u,
        ls_u     TYPE lty_u,
        ls_bank  TYPE ty_bank,
        lv_lamnt TYPE zicg_ta_bank_lt-lamnt,
        lv_limit TYPE p LENGTH 16 DECIMALS 2,
        lv_util  TYPE p LENGTH 16 DECIMALS 2,
        lv_rem   TYPE p LENGTH 16 DECIMALS 2,
        lv_key   TYPE c LENGTH 30,
        lv_txt   TYPE string.

  CHECK p_test = 'X' OR gt_good IS NOT INITIAL.

  LOOP AT gt_bank INTO ls_bank.

    CLEAR: lv_limit, lv_util, lv_rem, lv_lamnt.
    lv_key = ls_bank-hbkid.

    SELECT SINGLE lamnt FROM zicg_ta_bank_lt INTO lv_lamnt
      WHERE bukrs        = ls_bank-bukrs
        AND hbkid        = ls_bank-hbkid
        AND vfrom       <= sy-datum
        AND valid_to_dat >= sy-datum.
    IF sy-subrc <> 0.
      PERFORM add_log USING 'LIMIT CHECK' 0 lv_key ls_bank-bukrs c_warn
                            'No LC limit valid today in ZICG_TA_BANK_LT for this House Bank'.
      CONTINUE.
    ENDIF.
    CONDENSE lv_lamnt.
    REPLACE ALL OCCURRENCES OF ',' IN lv_lamnt WITH ''.
    IF lv_lamnt CO '0123456789.- '.
      TRY.
          lv_limit = lv_lamnt.
        CATCH cx_sy_conversion_error.
          CLEAR lv_limit.
      ENDTRY.
    ENDIF.

    REFRESH lt_u.
    SELECT lcintnum gjahr versb utilamnt lc_status lc_zzverty
      FROM zicg_ta_mmlcappl INTO TABLE lt_u
      WHERE bukrs  = ls_bank-bukrs
        AND hbkid  = ls_bank-hbkid
        AND status = 'X'.

    SORT lt_u BY lcintnum gjahr versb DESCENDING.
    DELETE ADJACENT DUPLICATES FROM lt_u COMPARING lcintnum gjahr.     "latest version only

    LOOP AT lt_u INTO ls_u.
      CHECK ls_u-lc_status = c_pend_apli OR ls_u-lc_status = c_applied
         OR ls_u-lc_status = c_live
         OR ( ( ls_u-lc_zzverty = 'A' OR ls_u-lc_zzverty = 'C' )
          AND ( ls_u-lc_status = c_under_pro OR ls_u-lc_status = c_pend_appr ) ).
      lv_util = lv_util + ls_u-utilamnt.
    ENDLOOP.

    IF p_test = 'X'.
      lv_util = lv_util + ls_bank-amount.
    ENDIF.

    lv_rem = lv_limit - lv_util.

    lv_txt = |Limit { lv_limit DECIMALS = 2 } / Utilised { lv_util DECIMALS = 2 } / Remaining { lv_rem DECIMALS = 2 }|.
    IF lv_rem < 0.
      lv_txt = |{ lv_txt } - OVER LIMIT: new LCs on this bank will be blocked|.
      PERFORM add_log USING 'LIMIT CHECK' 0 lv_key ls_bank-bukrs c_warn lv_txt.
    ELSE.
      PERFORM add_log USING 'LIMIT CHECK' 0 lv_key ls_bank-bukrs c_ok lv_txt.
    ENDIF.

  ENDLOOP.

* ---- one reminder : old BoE utilisation is not part of this load ----
  IF gt_good IS NOT INITIAL.
    PERFORM add_log USING 'BOE CHECK' 0 space space c_warn
      'BoE done against these LCs before go-live are not loaded - LC balance in BoE = full LC Real Value'.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  SHOW_LOG   (use the ALV Export button to save it to Excel)
*&---------------------------------------------------------------------*
FORM show_log.

  DATA: lt_fcat   TYPE slis_t_fieldcat_alv,
        ls_fcat   TYPE slis_fieldcat_alv,
        ls_layout TYPE slis_layout_alv,
        lv_title  TYPE lvc_title,
        lv_ok     TYPE c LENGTH 10,
        lv_wa     TYPE c LENGTH 10,
        lv_er     TYPE c LENGTH 10.

  IF gt_log IS INITIAL.
    MESSAGE 'No data was found in the selected file / folder.' TYPE 'S' DISPLAY LIKE 'W'.
    RETURN.
  ENDIF.

  DEFINE add_c.
    CLEAR ls_fcat.
    ls_fcat-fieldname = &1.
    ls_fcat-seltext_l = &2.
    ls_fcat-seltext_m = &2.
    ls_fcat-seltext_s = &2.
    ls_fcat-outputlen = &3.
    APPEND ls_fcat TO lt_fcat.
  END-OF-DEFINITION.

  add_c 'OBJECT' 'Object'          14.
  add_c 'ROW'    'File Row'         8.
  add_c 'KEY1'   'External LC No'  22.
  add_c 'KEY2'   'SAP LC / Field'  14.
  add_c 'MSGTY'  'Type'             4.
  add_c 'TEXT'   'Message'         90.

  CLEAR ls_layout.
  ls_layout-zebra             = 'X'.
  ls_layout-colwidth_optimize = 'X'.
  ls_layout-lights_fieldname  = 'LIGHT'.
  ls_layout-lights_tabname    = 'GT_LOG'.

  WRITE: gv_cnt_ok TO lv_ok LEFT-JUSTIFIED,
         gv_cnt_wa TO lv_wa LEFT-JUSTIFIED,
         gv_cnt_er TO lv_er LEFT-JUSTIFIED.

  IF p_test = 'X'.
    CONCATENATE 'TEST RUN (nothing saved) - OK:' lv_ok '| Warnings:' lv_wa '| Errors:' lv_er
           INTO lv_title SEPARATED BY space.
  ELSE.
    CONCATENATE 'UPDATE RUN - OK:' lv_ok '| Warnings:' lv_wa '| Errors:' lv_er
           INTO lv_title SEPARATED BY space.
  ENDIF.

  CALL FUNCTION 'REUSE_ALV_GRID_DISPLAY'
    EXPORTING
      i_callback_program = sy-repid
      i_grid_title       = lv_title
      is_layout          = ls_layout
      it_fieldcat        = lt_fcat
      i_save             = 'A'
    TABLES
      t_outtab           = gt_log
    EXCEPTIONS
      program_error      = 1
      OTHERS             = 2.

ENDFORM.

*&---------------------------------------------------------------------*
*Text elements
*----------------------------------------------------------------------*
* B00  Company Code
* B03  Round 1 - LC File (Live / Closed LCs)
* B04  Run Options
* B06  Round 2 - Attachments (folder)
*
* P_BUKRS   Company Code
* P_LCFILE  LC File (tab-delimited text)
* P_ATTDIR  Attachment Folder
* P_TEST    Test Run (no database update)

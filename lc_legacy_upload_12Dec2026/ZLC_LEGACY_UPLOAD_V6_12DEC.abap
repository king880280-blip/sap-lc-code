*&---------------------------------------------------------------------*
*& Report  ZLC_LEGACY_UPLOAD
*&---------------------------------------------------------------------*
*& LC / BoE / Foreign LC / Long Text / ATTACHMENTS - LEGACY UPLOADER (V6)
*&
*& V6 CHANGES (12.12.2026):
*&  1. READ_FILE now skips BOTH header rows (row 2 = description was
*&     read as data and gave a junk error line in every file).
*&  2. File 1 - 5 new columns at the END (old files still work):
*&     ZZUSNC_DAYS, ACCTYP, LCCLOSE, LCREASON, LCOTHRSN.
*&     Closed LC (97): LCCLOSE + LCREASON (N/E/C/B/O) mandatory,
*&     O needs LCOTHRSN, LC_ZZVERTY = 'C' (same as dialog closure).
*&  3. File 1 - header now also gets ZZPOSTFIN_CLR, LATEST_SHIP_DATE,
*&     EBELN (first PO), ZZREQBY / ZZREQDT, LCINTDT (blank = LC date).
*&  4. File 1 - checks added: External LC Date / 44C / Type of LC
*&     mandatory, External LC No. not twice in the file, PO belongs to
*&     the LC Company Code + Vendor, same PO currency, max 5 POs, PO
*&     balance (other active LCs) like GET_PO_AVAILABLE_BALANCE.
*&  5. File 1 - ZEILE blank = 1, 2, 3 ... per LC (blank gave duplicate
*&     key on the 2nd PO).
*&  6. P_KEEPN off: PO items, BoE, Foreign LC, long text and
*&     attachments now use the NEW number (old code wrote PO items
*&     under the legacy number). New number uses the FY interval
*&     (GJAHR+2(2)) like the dialog, not '01'.
*&  7. P_KEEPN on: warning when the legacy number is above the current
*&     level of the ZCS_LCNUM interval - set the level in SNRO, else
*&     the dialog will give the same number again.
*&  8. Attachments: bank LC copy is stored with DOC_TYPE 'EX' (the
*&     dialog Accept / mail only know 'EX'). File type BK or EX both
*&     work. New types AL (Amendment Letter), BC (Bank Closure
*&     Confirmation), OD = OT. Ticks ZZEXTLCCOPY / ZZOTHDOC /
*&     ZZAMENDLTR / ZZBANKCLOSE too. Running no. = MAX + 1 (as dialog).
*&  9. Long text lines sorted by LINE_NO as a number (10 after 9).
*& 10. Fiscal Year (blank) taken from the LC Date, not today.
*& 11. BoE used amount = BOE_ACC when filled, else TOTAMT (as dialog).
*& 12. All POs of one LC must be from one plant. Codes (LCTYPE, PARTSHIP,
*&     TRANSHIP, LCREASON ...) taken in upper case. PO rows 2..5 take
*&     LCTYPE / 43P / 43T / tolerance / 44C from the first row if blank.
*& 13. Template example rows: personal data replaced with dummy values.
*& 14. Rows where LC no. starts with SAMPLE (Excel example rows) are skipped.
*&
*& V5 CHANGES (this version):
*&  1. NEW FILE 5 - ATTACHMENTS, loaded by FOLDER SCAN (no Excel file).
*&     Point the program at a folder; it reads every file in it and
*&     works out which LC it belongs to FROM THE FILE NAME.
*&
*&     NAMING CONVENTION (mandatory):
*&         <InternalLCNo>_<DocType>.<ext>
*&         0010000141_PO.pdf     -> LC 0010000141, Purchase Order Copy
*&         0010000141_PI.pdf     -> LC 0010000141, Proforma Invoice Copy
*&         0010000141_BK.pdf     -> LC 0010000141, Bank issued LC copy
*&         0010000141_PO2.pdf    -> second PO copy for the same LC
*&
*&     - LC number must be the 10-digit internal number WITH leading
*&       zeros, exactly as it appears in SAP.
*&     - DocType is the 2 characters after the underscore. Anything
*&       after those 2 characters (1, 2, A, _OLD ...) is ignored, so
*&       several files of the same type can sit in the same folder.
*&     - Any file whose name does not follow this pattern is reported
*&       in the log as skipped - nothing is guessed.
*&
*&  2. P_ATTSUB (default on): when a PO/PI attachment loads, the
*&     matching checkbox on the LC header (PO_COPY / PI_COPY) is
*&     ticked too. This keeps FORM VALIDATE_LC_ATTACH_COUNT in
*&     ZICG_PRG_APLC_008 happy - it compares ticked boxes against
*&     attached files, so a tick without a file (or a file without a
*&     tick) makes the LC unusable later during Amendment/Closure.
*&     Switch it off only if the checkboxes are maintained by hand.
*&
*&  3. Attachments are loaded LAST, after Files 1-4, so an LC created
*&     by File 1 in the same run can already receive its documents.
*&
*& V4 CHANGES (previous version):
*&  1. Column order reworked to follow the way the user actually fills
*&     an LC on screen 100: identification -> PO -> overrides ->
*&     amount computation -> terms & conditions -> vendor bank.
*&  2. PO-DERIVED COLUMNS ARE OPTIONAL. Leave them blank in the
*&     file and the program fetches the same values the screen would
*&     (EKKO/EKPO/LFA1/T001/T001W/ADRC), exactly like MODULE GET_PODET
*&     and FORM AUTOFILL_LC_PARTIES do. Fill a column only when you
*&     want to override what the PO says.
*&  3. AMOUNTS ARE TAKEN FROM THE FILE AS-IS (no recalculation). The
*&     Excel template carries the same formula chain as MODULE
*&     USER_COMMAND_102, so whatever the user sees in Excel is what
*&     gets loaded.
*&  4. FILE 4 - long texts for 46A / 47A. These are SAPscript texts
*&     (object ZLC, IDs Z46A / Z47A), not table columns, so one row
*&     per text LINE. ADDI_COND1 / ADDI_COND2 get the first line as
*&     the on-screen preview, same as FORM EDIT_LC_LONG_TEXT.
*&  5. Every file accepts EITHER the internal LC number (LCINTNUM) or
*&     the external/bank LC number (LCDOCNO) as the key - see below.
*&  6. Header rows: the template has TWO header rows (row 1 =
*&     technical field name, row 2 = business description), so
*&     READ_FILE skips 2 rows instead of 1.
*&
*& WHICH LC NUMBER TO USE AS THE KEY
*&   File 1 (LC) always defines the LC, so it needs LCINTNUM.
*&   Files 2, 3 and 4 point BACK at an LC that File 1 created (or that
*&   already exists). For those you may fill EITHER column:
*&     - LCINTNUM filled -> used directly (fastest, no lookup)
*&     - LCINTNUM blank + LCDOCNO filled -> the program finds the LC by
*&       its external/bank number and uses that LC's internal number
*&   File 5 (attachments) has no columns at all - the LC number comes
*&   from the FILE NAME, so it must be the INTERNAL number.
*&
*&   File 1  LC (header + PO items + vendor bank, one row per PO line)
*&           -> ZICG_TA_MMLCAPPL + ZICG_TA_LCAP_TRN + ZICG_VEN_BNK_DTL
*&   File 2  BoE (header + invoice items, one row per invoice)
*&           -> ZLC_BOE_REQ + ZLC_BOE_REQ_ITM + ZICG_TA_MMLCBOE
*&   File 3  Foreign LC Acceptance (one row per request)
*&           -> ZICG_TA_FLCREQ + ZICG_TA_FLCPOST
*&   File 4  Long Texts 46A / 47A (one row per text line)
*&           -> STXH / STXL via SAVE_TEXT, + ADDI_COND1 / ADDI_COND2
*&   File 5  Attachments (folder scan, name-driven)
*&           -> ZICG_TA_LCATTACH  (+ PO_COPY / PI_COPY on the header)
*&
*& HOW THE "ONE ROW = ONE PO / ONE INVOICE" FILE WORKS
*&   Every row of File 1 carries the FULL LC header PLUS one PO line.
*&   If an LC has 3 POs, that LC appears as 3 rows - header columns
*&   repeat, only the PO columns change. The program reads the header
*&   ONCE per LC (from the FIRST row for that LC) and loads every row
*&   as a PO item. Vendor Bank and Terms & Conditions columns also
*&   only need to be filled on that first row.
*&   File 2 works the same way for BoE header + invoice items.
*&
*& DESIGN RULES
*&  1. Data-load only - no FI postings. Legacy BoE / Foreign LC
*&     accounting documents are already posted; their document number
*&     is given in the file and only VALIDATED against BKPF.
*&  2. Legacy LC always loads as VERSB = '00', STATUS = 'X'.
*&  3. P_KEEPN ticked = keep the legacy LC number as-is (recommended).
*&     Unticked = a new number is generated from ZCS_LCNUM.
*&     NOTE: with P_KEEPN unticked the attachment folder scan cannot
*&     match anything, because the file names carry the LEGACY number
*&     while the LC is stored under a brand new one. Keep P_KEEPN on
*&     whenever attachments are part of the same cutover.
*&  4. ALWAYS run with P_TEST ticked first - nothing is written to the
*&     database, only validated, and the full result is shown in the
*&     ALV log (green = will load, yellow = skipped, red = error).
*&     For attachments the test run also proves every file can be read
*&     and that its name maps to a real LC.
*&  5. In the real update run, each object commits separately; if an
*&     LC header fails, its PO items / vendor bank / BoE / Foreign LC /
*&     long text / attachment rows are skipped automatically.
*&  6. Rows for the same LC / BoE request do NOT need to be physically
*&     adjacent - the program sorts internally before grouping.
*&
*& FILE FORMAT: Tab-delimited .TXT (Excel "Save As -> Text (Tab
*& delimited)"). Rows 1 AND 2 = header lines, both skipped.
*& Dates: DD.MM.YYYY.  Amounts: 1234.56 (no thousand separator).
*& Attachments are binary files (PDF/JPG/...) - no text file needed.
*&
*& Tick P_TEMPL and run once (no file paths needed) to get all 4
*& template files - with filled example rows - on your desktop.
*&
*& NOTE: EXISTS( SELECT ... ) is not supported by the syntax check on
*& this system, so all EXISTS / NOT EXISTS checks use classic
*& SELECT SINGLE COUNT(*) into a flag variable instead.
*&---------------------------------------------------------------------*
REPORT zlc_legacy_upload MESSAGE-ID zicg_aplc.

TYPE-POOLS: slis.

TABLES: zicg_ta_mmlcappl.

*&---------------------------------------------------------------------*
*& CONSTANTS
*&---------------------------------------------------------------------*
CONSTANTS:
  c_tab        TYPE c VALUE cl_abap_char_utilities=>horizontal_tab,
  c_ok         TYPE c VALUE 'S',
  c_warn       TYPE c VALUE 'W',
  c_err        TYPE c VALUE 'E',
  c_lc_live    TYPE numc2 VALUE '99',
  c_lc_compl   TYPE numc2 VALUE '97',
  c_fin_lvl    TYPE numc2 VALUE '99',
  c_boe_posted TYPE c LENGTH 2 VALUE '03',
  c_flc_posted TYPE c LENGTH 2 VALUE '03',
  c_txt_obj    TYPE thead-tdobject VALUE 'ZLC',
  c_txt_46a    TYPE thead-tdid     VALUE 'Z46A',
  c_txt_47a    TYPE thead-tdid     VALUE 'Z47A'.

*&--- this block is new added - attachment doc types -------------------*
CONSTANTS:
  c_doc_po     TYPE c LENGTH 2 VALUE 'PO',     "Purchase Order Copy
  c_doc_pi     TYPE c LENGTH 2 VALUE 'PI',     "Proforma Invoice Copy
  c_doc_bk     TYPE c LENGTH 2 VALUE 'BK',     "Bank issued LC copy (old name, stored as EX)
  c_doc_ex     TYPE c LENGTH 2 VALUE 'EX',     "Bank issued LC copy - this line is new added - 12.12.2026 dialog only knows EX
  c_doc_ot     TYPE c LENGTH 2 VALUE 'OT',     "Other supporting doc
  c_doc_od     TYPE c LENGTH 2 VALUE 'OD',     "Other supporting doc (same as OT) - this line is new added - 12.12.2026
  c_doc_al     TYPE c LENGTH 2 VALUE 'AL',     "Amendment Letter - this line is new added - 12.12.2026
  c_doc_bc     TYPE c LENGTH 2 VALUE 'BC',     "Bank Closure Confirmation - this line is new added - 12.12.2026
  c_max_po     TYPE i          VALUE 5.        "max POs per LC, same as dialog - this line is new added - 12.12.2026

*&---------------------------------------------------------------------*
*& TYPES
*&---------------------------------------------------------------------*
* ============================================================
* File 1 : LC  (header + PO item + vendor bank, all in ONE row)
*
* Column order follows the screen-100 data entry flow:
*   STEP 1  identification
*   STEP 2  PO assignment          <- most header data derives from here
*   STEP 3  master/override fields (blank = take from PO)
*   STEP 4  amount computation     (values as calculated in Excel)
*   STEP 5  terms & conditions
*   STEP 6  vendor bank
* ============================================================
TYPES: BEGIN OF ty_f_lc,
*        ===== STEP 1 : IDENTIFICATION =====
         lc_category        TYPE c LENGTH 4,     "DOM / FRGN   (blank = DOM)
         lcintnum           TYPE c LENGTH 10,    "Legacy Internal LC No.
         lc_status          TYPE c LENGTH 2,     "99 = Live, 97 = Closed
         lcdocno            TYPE c LENGTH 20,    "External (Bank) LC No.
         lcdocdt            TYPE c LENGTH 10,    "External LC Date  DD.MM.YYYY
         lcintdt            TYPE c LENGTH 10,    "LC Date           DD.MM.YYYY
         gjahr              TYPE c LENGTH 4,     "Fiscal Year (blank = derived)
*        ===== STEP 2 : PO ASSIGNMENT =====
         ebeln              TYPE c LENGTH 10,    "PO Number   <- REQUIRED
         zeile              TYPE c LENGTH 5,     "Line no. 1,2,3...
         lcamt              TYPE c LENGTH 20,    "LC Amount against this PO
*        ===== STEP 3 : MASTER / OVERRIDE (blank = derived from PO) ==
         vertical           TYPE c LENGTH 10,    "REQUIRED - not on the PO
         hbkid              TYPE c LENGTH 5,     "REQUIRED - not on the PO
         hktid              TYPE c LENGTH 5,     "Bank Account ID
         lctype             TYPE c LENGTH 1,     "U / S - REQUIRED
         nature_of_lc       TYPE c LENGTH 10,    "blank = IREV
         bukrs              TYPE c LENGTH 4,     "blank = EKKO-BUKRS
         lifnr              TYPE c LENGTH 10,    "blank = EKKO-LIFNR
         waers              TYPE c LENGTH 5,     "blank = EKKO-WAERS
         wkurs              TYPE c LENGTH 15,    "blank = EKKO-WKURS
         aedat              TYPE c LENGTH 10,    "blank = EKKO-BEDAT
         poval              TYPE c LENGTH 20,    "blank = SUM(EKPO-NETWR)
         item_waers         TYPE c LENGTH 5,     "blank = EKKO-WAERS
         zterm              TYPE c LENGTH 4,     "blank = EKKO-ZTERM
         inco1              TYPE c LENGTH 3,     "blank = EKKO-INCO1
         maktx              TYPE c LENGTH 40,    "blank = EKPO-TXZ01
         lastship           TYPE c LENGTH 10,    "44C Latest Shipment Date
         lastnego           TYPE c LENGTH 10,    "blank = LASTSHIP + 21
         expdate            TYPE c LENGTH 10,    "31D blank = LASTSHIP + 21
         place_of_expiry    TYPE c LENGTH 50,    "31D Place of Expiry
         perin              TYPE c LENGTH 20,    "Proforma Invoice No.
         perdt              TYPE c LENGTH 10,    "Proforma Invoice Date
         applicant          TYPE c LENGTH 250,   "50  blank = company code
         consignee          TYPE c LENGTH 250,   "    blank = PO plant
         beneficiary        TYPE c LENGTH 250,   "59  blank = vendor master
         beneficiary_contact TYPE c LENGTH 100,
         ernam              TYPE c LENGTH 12,    "Created By (legacy)
*        ===== STEP 4 : AMOUNT COMPUTATION (values from Excel) =====
         amt_of_material    TYPE c LENGTH 20,
         cgst               TYPE c LENGTH 10,
         sgst               TYPE c LENGTH 10,
         igst               TYPE c LENGTH 10,
         add_gst            TYPE c LENGTH 20,
         sub_total          TYPE c LENGTH 20,
         less_tds           TYPE c LENGTH 20,
         amt_adv_minus      TYPE c LENGTH 20,
         balance_amt        TYPE c LENGTH 20,
         add_interest       TYPE c LENGTH 10,    "interest rate % p.a.
         interest_day       TYPE c LENGTH 10,    "interest days
         added_interest_amt TYPE c LENGTH 20,
         add_gst_interest   TYPE c LENGTH 20,
         debit_note         TYPE c LENGTH 20,
         less_tds_10        TYPE c LENGTH 20,
         total_interest     TYPE c LENGTH 20,
         amt_of_lc          TYPE c LENGTH 20,
         tolerance          TYPE c LENGTH 10,    "tolerance %
         lcbnkamt           TYPE c LENGTH 20,    "LC Bank Value
         lcrealamt          TYPE c LENGTH 20,    "Final LC amount (doc.curr.)
         utilamnt           TYPE c LENGTH 20,    "LC amount in INR
         amt_in_word        TYPE c LENGTH 250,
*        ===== STEP 5 : TERMS & CONDITIONS (SWIFT, screen 0105) =====
         var_in_lc_amt      TYPE c LENGTH 20,    "39A blank = NA
         credit_avl_by      TYPE c LENGTH 100,   "41D
         credit_mode        TYPE c LENGTH 50,
         usance_drafts      TYPE c LENGTH 100,   "42C
         drafts_drawn       TYPE c LENGTH 100,   "42A
         deferred_payment   TYPE c LENGTH 20,    "42P
         partship           TYPE c LENGTH 2,     "43P blank = NA
         tranship           TYPE c LENGTH 2,     "43T blank = NA
         shimpent_from      TYPE c LENGTH 100,   "44A blank = ANYWHERE IN INDIA
         shimpent_to        TYPE c LENGTH 250,   "44B blank = PO plant
         desc_of_goods      TYPE c LENGTH 500,   "45A
         addi_cond1         TYPE c LENGTH 1000,  "46A preview (full text = File 4)
         addi_cond2         TYPE c LENGTH 1000,  "47A preview (full text = File 4)
         charges            TYPE c LENGTH 250,   "71B
         doc_present        TYPE c LENGTH 250,   "48
         confirm_inst       TYPE c LENGTH 100,   "49
         credit_to_advised  TYPE c LENGTH 250,   "57A/D
         instruc_for_bnk    TYPE c LENGTH 250,   "78
*        ===== STEP 6 : VENDOR BANK (first PO row of the LC only) ====
         bank_name          TYPE c LENGTH 60,
         branch             TYPE c LENGTH 40,
         account_no         TYPE c LENGTH 20,
         ifsc_code          TYPE c LENGTH 15,
         swift_code         TYPE c LENGTH 15,
         contact_person     TYPE c LENGTH 40,
         contact_number     TYPE c LENGTH 20,
         email_id           TYPE c LENGTH 60,
*        ===== STEP 7 : new columns - 12.12.2026 (kept at the END so old files still work) =====
         zzusnc_days        TYPE c LENGTH 5,     "Usance Period in days (Usance LC)   - this line is new added
         acctyp             TYPE c LENGTH 40,    "CC Account No. (bank letter)        - this line is new added
         lcclose            TYPE c LENGTH 10,    "LC Close Date (Closed LC)           - this line is new added
         lcreason           TYPE c LENGTH 1,     "Close Reason N/E/C/B/O (Closed LC)  - this line is new added
         lcothrsn           TYPE c LENGTH 100,   "Other Close Reason (LCREASON = O)   - this line is new added
*        ---- helper, NOT a file column (kept last on purpose) ----
         seq                TYPE i,
       END OF ty_f_lc.

* ============================================================
* File 2 : BoE  (header + invoice items, one row per invoice)
* ============================================================
TYPES: BEGIN OF ty_f_boe,
*        ---- BoE HEADER (same on every row of this request) ----
         bukrs     TYPE c LENGTH 4,
         lcintnum  TYPE c LENGTH 10,    "internal LC no. (or leave blank...)
         lcdocno   TYPE c LENGTH 20,    "...and give the external LC no. here
         reqno     TYPE c LENGTH 10,    "Legacy BoE request no.
         gjahr     TYPE c LENGTH 4,     "BoE fiscal year
         lifnr     TYPE c LENGTH 10,
         werks     TYPE c LENGTH 4,
         totamt    TYPE c LENGTH 20,    "Total BoE amount (all invoices)
         waers     TYPE c LENGTH 5,
         zfbdt     TYPE c LENGTH 10,    "Due date          DD.MM.YYYY
         boe_doc   TYPE c LENGTH 10,    "Already posted FI document (KZ)
         ernam     TYPE c LENGTH 12,
         erdat     TYPE c LENGTH 10,
         fin_name  TYPE c LENGTH 12,
         fin_date  TYPE c LENGTH 10,
*        ---- INVOICE ITEM (changes on every row) ----
         zeile     TYPE c LENGTH 5,
         ebeln     TYPE c LENGTH 10,
         inv_belnr TYPE c LENGTH 10,    "Vendor invoice document
         inv_gjahr TYPE c LENGTH 4,     "Invoice document's own year
         inv_buzei TYPE c LENGTH 3,
         wrbtr     TYPE c LENGTH 20,    "Invoice open amount
         boe_amt   TYPE c LENGTH 20,    "Amount claimed on this BoE
         po_remark TYPE c LENGTH 100,
*        ---- helper, NOT a file column ----
         seq       TYPE i,
       END OF ty_f_boe.

* ============================================================
* File 3 : FOREIGN LC ACCEPTANCE (one row per request)
* ============================================================
TYPES: BEGIN OF ty_f_flc,
         bukrs    TYPE c LENGTH 4,
         lcintnum TYPE c LENGTH 10,     "internal LC no. (or leave blank...)
         lcdocno  TYPE c LENGTH 20,     "...and give the external LC no. here
         reqno    TYPE c LENGTH 10,     "Legacy FLC request no.
         ebeln    TYPE c LENGTH 10,
         ebelp    TYPE c LENGTH 5,
         lifnr    TYPE c LENGTH 10,
         werks    TYPE c LENGTH 4,
         prctr    TYPE c LENGTH 10,
         waers    TYPE c LENGTH 5,
         dpamt_fc TYPE c LENGTH 20,
         wkurs    TYPE c LENGTH 15,
         dpamt_lc TYPE c LENGTH 20,
         dpdat    TYPE c LENGTH 10,
         belnr_l  TYPE c LENGTH 10,     "Liability doc (KR) - already posted
         gjahr_l  TYPE c LENGTH 4,
         belnr_a  TYPE c LENGTH 10,     "Advance doc (KZ)   - already posted
         gjahr_a  TYPE c LENGTH 4,
         gkont    TYPE c LENGTH 10,     "Control G/L
         mwskz    TYPE c LENGTH 2,
         ernam    TYPE c LENGTH 12,
         erdat    TYPE c LENGTH 10,
       END OF ty_f_flc.

* ============================================================
* File 4 : LONG TEXTS 46A / 47A - one row per TEXT LINE
*   TDID   = Z46A (46A Documents Required / Additional Condition)
*            Z47A (47A Additional Conditions)
*   LINE_NO controls the order of the lines within one text.
* ============================================================
TYPES: BEGIN OF ty_f_txt,
         lcintnum  TYPE c LENGTH 10,    "internal LC no. (or leave blank...)
         lcdocno   TYPE c LENGTH 20,    "...and give the external LC no. here
         tdid      TYPE c LENGTH 4,     "Z46A / Z47A
         line_no   TYPE c LENGTH 5,     "1,2,3... order within the text
         text_line TYPE c LENGTH 132,   "one printed line of the text
*        ---- helper, NOT a file column ----
         seq       TYPE i,
       END OF ty_f_txt.

* ============================================================
* File 5 : ATTACHMENTS - this block is new added
*   Not a text file. The folder is scanned and each file name is
*   parsed into LC number + document type:
*       0010000141_PO.pdf  ->  LCINTNUM 0010000141, DOC_TYPE PO
*   FULLPATH is what GUI_UPLOAD is finally given.
* ============================================================
TYPES: BEGIN OF ty_f_att,
         lcintnum  TYPE zicg_ta_mmlcappl-lcintnum,
         doc_type  TYPE c LENGTH 2,
         file_name TYPE c LENGTH 120,     "name only, as stored in the table
         fullpath  TYPE string,           "folder + name, for GUI_UPLOAD
         seq       TYPE i,
       END OF ty_f_att.

* ---------- LOG ----------
TYPES: BEGIN OF ty_log,
         light  TYPE c LENGTH 1,          "1 red / 2 yellow / 3 green
         object TYPE c LENGTH 14,
         row    TYPE i,
         key1   TYPE c LENGTH 20,         "LC number
         key2   TYPE c LENGTH 20,         "PO / item / reqno / text id
         msgty  TYPE c LENGTH 1,
         text   TYPE c LENGTH 200,
       END OF ty_log.

*&---------------------------------------------------------------------*
*& GLOBAL DATA
*&---------------------------------------------------------------------*
DATA: gt_f_lc  TYPE STANDARD TABLE OF ty_f_lc,
      gt_f_boe TYPE STANDARD TABLE OF ty_f_boe,
      gt_f_flc TYPE STANDARD TABLE OF ty_f_flc,
      gt_f_txt TYPE STANDARD TABLE OF ty_f_txt.

DATA: gt_f_att TYPE STANDARD TABLE OF ty_f_att.   "this line is new added

DATA: gt_log TYPE STANDARD TABLE OF ty_log,
      gs_log TYPE ty_log.

DATA: gt_bad_lc  TYPE STANDARD TABLE OF zicg_ta_mmlcappl-lcintnum,
      gt_good_lc TYPE STANDARD TABLE OF zicg_ta_mmlcappl-lcintnum.

* this block is new added - 12.12.2026
* legacy LC no. -> LC no. in SAP (same when P_KEEPN is on)
TYPES: BEGIN OF ty_lcmap,
         old TYPE zicg_ta_mmlcappl-lcintnum,
         new TYPE zicg_ta_mmlcappl-lcintnum,
       END OF ty_lcmap,
       BEGIN OF ty_po_use,
         ebeln  TYPE ekko-ebeln,
         amount TYPE p LENGTH 16 DECIMALS 2,
       END OF ty_po_use.
DATA: gt_lcmap  TYPE SORTED TABLE OF ty_lcmap WITH UNIQUE KEY old,
      gt_po_use TYPE STANDARD TABLE OF ty_po_use,          "test run: PO amount taken by File 1
      gt_docno  TYPE SORTED TABLE OF zicg_ta_mmlcappl-lcdocno WITH UNIQUE KEY table_line.
* end of new block

DATA: gv_cnt_ok TYPE i,
      gv_cnt_wa TYPE i,
      gv_cnt_er TYPE i.

*&---------------------------------------------------------------------*
*& SELECTION SCREEN
*&---------------------------------------------------------------------*
SELECTION-SCREEN BEGIN OF BLOCK b0 WITH FRAME TITLE TEXT-b00.
PARAMETERS: p_bukrs TYPE zicg_ta_mmlcappl-bukrs OBLIGATORY MEMORY ID buk.
SELECTION-SCREEN END OF BLOCK b0.

SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE TEXT-b01.
PARAMETERS: p_lcfile TYPE localfile.        "File 1 - LC
SELECTION-SCREEN END OF BLOCK b1.

SELECTION-SCREEN BEGIN OF BLOCK b2 WITH FRAME TITLE TEXT-b02.
PARAMETERS: p_bofile TYPE localfile.        "File 2 - BoE
SELECTION-SCREEN END OF BLOCK b2.

SELECTION-SCREEN BEGIN OF BLOCK b3 WITH FRAME TITLE TEXT-b03.
PARAMETERS: p_flc TYPE localfile.           "File 3 - Foreign LC
SELECTION-SCREEN END OF BLOCK b3.

SELECTION-SCREEN BEGIN OF BLOCK b5 WITH FRAME TITLE TEXT-b05.
PARAMETERS: p_txtfl TYPE localfile.         "File 4 - Long Texts 46A/47A
SELECTION-SCREEN END OF BLOCK b5.

*&--- this block is new added - File 5 : Attachments (folder scan) -----*
SELECTION-SCREEN BEGIN OF BLOCK b6 WITH FRAME TITLE TEXT-b06.
PARAMETERS: p_attdir TYPE localfile,              "folder holding the documents
            p_attsub AS CHECKBOX DEFAULT 'X'.     "also tick PO_COPY / PI_COPY
SELECTION-SCREEN END OF BLOCK b6.

SELECTION-SCREEN BEGIN OF BLOCK b4 WITH FRAME TITLE TEXT-b04.
PARAMETERS: p_test  AS CHECKBOX DEFAULT 'X',   "Test Run (no DB update)
            p_keepn AS CHECKBOX DEFAULT 'X',   "Keep legacy LC number
            p_chkfi AS CHECKBOX DEFAULT 'X',   "Validate FI docs in BKPF
            p_deriv AS CHECKBOX DEFAULT 'X',   "Derive blank fields from PO
            p_templ AS CHECKBOX,               "Only download templates
            p_logfl TYPE localfile.            "Optional: download log
SELECTION-SCREEN END OF BLOCK b4.

*&---------------------------------------------------------------------*
*& F4 for file paths
*&---------------------------------------------------------------------*
*&      Form  CHECK_LC_POS                "this FORM is new added - 12.12.2026
*&      All PO rows of one LC checked together, same rules as the dialog
*&      (MODULE GET_PODET / GET_PO_AVAILABLE_BALANCE):
*&      max 5 POs, no PO twice, PO company code / vendor / currency same
*&      as the LC, all POs from one plant, LC amount not more than the
*&      open PO balance. First problem found is returned as text.
*&---------------------------------------------------------------------*
FORM check_lc_pos USING    ps_h   TYPE ty_f_lc
                  CHANGING pc_txt TYPE c.

  TYPES: BEGIN OF lty_po,
           ebeln TYPE ekko-ebeln,
         END OF lty_po.

  DATA: ls_r     TYPE ty_f_lc,
        lt_po    TYPE SORTED TABLE OF lty_po WITH UNIQUE KEY ebeln,
        ls_po    TYPE lty_po,
        lv_cnt   TYPE i,
        lv_bukrs TYPE ekko-bukrs,
        lv_lifnr TYPE ekko-lifnr,
        lv_waers TYPE ekko-waers,
        lv_hlif  TYPE ekko-lifnr,
        lv_werks TYPE ekpo-werks,
        lv_werk1 TYPE ekpo-werks,
        lv_poval TYPE p LENGTH 16 DECIMALS 2,
        lv_used  TYPE p LENGTH 16 DECIMALS 2,
        lv_lcamt TYPE p LENGTH 16 DECIMALS 2,
        lv_bal   TYPE p LENGTH 16 DECIMALS 2,
        lv_c     TYPE c LENGTH 20,
        lv_ok    TYPE c.

  CLEAR pc_txt.
  lv_hlif = ps_h-lifnr.

  LOOP AT gt_f_lc INTO ls_r WHERE bukrs = ps_h-bukrs AND lcintnum = ps_h-lcintnum.

    CHECK ls_r-ebeln IS NOT INITIAL.
    lv_cnt = lv_cnt + 1.

    IF lv_cnt > c_max_po.
      pc_txt = 'More than 5 POs given for one LC - dialog allows max 5'.
      RETURN.
    ENDIF.

    ls_po-ebeln = ls_r-ebeln.
    INSERT ls_po INTO TABLE lt_po.
    IF sy-subrc <> 0.
      CONCATENATE 'PO' ls_r-ebeln 'given twice for the same LC' INTO pc_txt SEPARATED BY space.
      RETURN.
    ENDIF.

    CLEAR: lv_bukrs, lv_lifnr, lv_waers.
    SELECT SINGLE bukrs lifnr waers FROM ekko INTO (lv_bukrs, lv_lifnr, lv_waers)
      WHERE ebeln = ls_r-ebeln.
    IF sy-subrc <> 0.
      CONTINUE.                       "message comes on the PO item row
    ENDIF.

    IF lv_bukrs <> ps_h-bukrs.
      CONCATENATE 'PO' ls_r-ebeln 'belongs to another Company Code' INTO pc_txt SEPARATED BY space.
      RETURN.
    ENDIF.
    IF lv_hlif IS NOT INITIAL AND lv_lifnr <> lv_hlif.
      CONCATENATE 'PO' ls_r-ebeln 'vendor is not the LC vendor' ps_h-lifnr INTO pc_txt SEPARATED BY space.
      RETURN.
    ENDIF.
    IF ps_h-waers IS NOT INITIAL AND lv_waers <> ps_h-waers.
      CONCATENATE 'PO' ls_r-ebeln 'currency' lv_waers 'is not the LC currency' ps_h-waers
             INTO pc_txt SEPARATED BY space.
      RETURN.
    ENDIF.

    CLEAR lv_werks.
    SELECT werks UP TO 1 ROWS FROM ekpo INTO lv_werks
      WHERE ebeln = ls_r-ebeln AND loekz = space
      ORDER BY ebelp.
    ENDSELECT.
    IF lv_werk1 IS INITIAL.
      lv_werk1 = lv_werks.
    ELSEIF lv_werks IS NOT INITIAL AND lv_werks <> lv_werk1.
      CONCATENATE 'PO' ls_r-ebeln 'is from plant' lv_werks '- all POs of one LC must be from one plant'
             INTO pc_txt SEPARATED BY space.
      RETURN.
    ENDIF.

*   ---- open PO balance ----
    CLEAR: lv_poval, lv_used, lv_lcamt.
    SELECT SUM( netwr ) FROM ekpo INTO lv_poval
      WHERE ebeln = ls_r-ebeln AND loekz = space.
    PERFORM get_po_used USING ls_r-ebeln ps_h-lcintnum CHANGING lv_used.
    PERFORM conv_amt USING ls_r-lcamt CHANGING lv_lcamt lv_ok.
    lv_bal = lv_poval - lv_used.
    IF lv_ok = 'X' AND lv_lcamt > lv_bal + 1.          "1 rupee rounding allowed
      WRITE lv_bal TO lv_c LEFT-JUSTIFIED NO-GROUPING.
      CONCATENATE 'LC amount of PO' ls_r-ebeln 'is more than PO open balance' lv_c
             INTO pc_txt SEPARATED BY space.
      RETURN.
    ENDIF.

  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  CHECK_NR_LEVEL              "this FORM is new added - 12.12.2026
*&      Keep legacy LC no. is on : if the legacy no. is inside the
*&      ZCS_LCNUM interval and above its current level, the dialog will
*&      give the same no. again later (duplicate key). Only a warning,
*&      the interval level has to be set in SNRO before go-live.
*&---------------------------------------------------------------------*
FORM check_nr_level USING ps_db  TYPE zicg_ta_mmlcappl
                          pv_row TYPE i.

  DATA: ls_nriv TYPE nriv,
        lv_nr   TYPE nriv-nrrangenr,
        lv_no   TYPE n LENGTH 20,
        lv_from TYPE n LENGTH 20,
        lv_to   TYPE n LENGTH 20,
        lv_lvl  TYPE n LENGTH 20,
        lv_txt  TYPE c LENGTH 200.

  CHECK ps_db-lcintnum CO '0123456789 '.

  lv_nr = ps_db-gjahr+2(2).
  SELECT SINGLE * FROM nriv INTO ls_nriv
    WHERE object    = 'ZCS_LCNUM'
      AND subobject = ps_db-bukrs
      AND nrrangenr = lv_nr.
  IF sy-subrc <> 0.
    CONCATENATE 'No ZCS_LCNUM interval' lv_nr 'for this Company Code - create it in SNRO before go-live'
           INTO lv_txt SEPARATED BY space.
    PERFORM add_log USING 'LC HEADER' pv_row ps_db-lcintnum 'SNRO' c_warn lv_txt.
    RETURN.
  ENDIF.

  lv_no   = ps_db-lcintnum.
  lv_from = ls_nriv-fromnumber.
  lv_to   = ls_nriv-tonumber.
  lv_lvl  = ls_nriv-nrlevel.
  IF lv_no >= lv_from AND lv_no <= lv_to AND lv_no > lv_lvl.
    CONCATENATE 'Legacy LC no. is above the ZCS_LCNUM level of interval' lv_nr
                '- set the level in SNRO, else the dialog will give this no. again'
           INTO lv_txt SEPARATED BY space.
    PERFORM add_log USING 'LC HEADER' pv_row ps_db-lcintnum 'SNRO' c_warn lv_txt.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_lcfile.
  PERFORM f4_file CHANGING p_lcfile.
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_bofile.
  PERFORM f4_file CHANGING p_bofile.
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_flc.
  PERFORM f4_file CHANGING p_flc.
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_txtfl.
  PERFORM f4_file CHANGING p_txtfl.
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_logfl.
  PERFORM f4_file CHANGING p_logfl.

*&--- this block is new added - folder picker, not a file picker -------*
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_attdir.
  PERFORM f4_folder CHANGING p_attdir.

*&--- this block is new added - warn about the P_KEEPN / attachment clash
AT SELECTION-SCREEN.
* this block is changed - 12.12.2026 - legacy no. is now mapped to the new
* no. (GT_LCMAP), so attachments also work with P_KEEPN off - no error here
*  IF p_attdir IS NOT INITIAL AND p_keepn IS INITIAL AND p_templ IS INITIAL.
*    MESSAGE 'Attachments need "Keep legacy LC number" ticked - file names carry the legacy number'
*            TYPE 'E'.
*  ENDIF.

*&---------------------------------------------------------------------*
START-OF-SELECTION.

  IF p_templ = 'X'.
    PERFORM download_templates.
    RETURN.
  ENDIF.

  PERFORM read_file USING p_lcfile CHANGING gt_f_lc.
  PERFORM read_file USING p_bofile CHANGING gt_f_boe.
  PERFORM read_file USING p_flc    CHANGING gt_f_flc.
  PERFORM read_file USING p_txtfl  CHANGING gt_f_txt.

  PERFORM process_lc_flat.
  PERFORM process_boe_flat.
  PERFORM process_flc.
  PERFORM process_long_text.

* this block is new added - attachments run LAST, so an LC created by
* File 1 in this same run can already receive its documents
  PERFORM scan_attachment_folder.
  PERFORM process_attachments.

END-OF-SELECTION.

  IF p_templ = 'X'.
    RETURN.
  ENDIF.

  PERFORM show_log.

  IF p_logfl IS NOT INITIAL.
    PERFORM download_log.
  ENDIF.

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
*&      Form  F4_FOLDER                      "this FORM is new added
*&      Directory picker for the attachment folder. FILE_OPEN_DIALOG
*&      would force the user to pick one single file, which is not
*&      what we want here - we scan the whole folder.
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
FORM add_log USING pv_obj  LIKE gs_log-object
                   pv_row  LIKE gs_log-row
                   pv_key1 TYPE any
                   pv_key2 TYPE any
                   pv_ty   LIKE gs_log-msgty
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
*&      Form  CONV_DATE   (DD.MM.YYYY  ->  internal)
*&---------------------------------------------------------------------*
FORM conv_date USING    pv_in  TYPE any
               CHANGING pc_out TYPE d
                        pc_ok  TYPE c.

  DATA: lv_c TYPE c LENGTH 10.

  CLEAR: pc_out, pc_ok.
  lv_c = pv_in.
  CONDENSE lv_c NO-GAPS.

  IF lv_c IS INITIAL.
    pc_ok = 'X'.            "blank date is allowed
    RETURN.
  ENDIF.

  CALL FUNCTION 'CONVERT_DATE_TO_INTERNAL'
    EXPORTING
      date_external            = lv_c
    IMPORTING
      date_internal            = pc_out
    EXCEPTIONS
      date_external_is_invalid = 1
      OTHERS                   = 2.

  IF sy-subrc = 0.
    pc_ok = 'X'.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  CONV_AMT    (char -> packed, comma-safe)
*&---------------------------------------------------------------------*
FORM conv_amt USING    pv_in  TYPE any
              CHANGING pc_out TYPE any
                       pc_ok  TYPE c.

  DATA: lv_c TYPE c LENGTH 25.

  CLEAR: pc_out, pc_ok.
  lv_c = pv_in.
  REPLACE ALL OCCURRENCES OF ',' IN lv_c WITH space.
  REPLACE ALL OCCURRENCES OF '"' IN lv_c WITH space.
  CONDENSE lv_c NO-GAPS.

  IF lv_c IS INITIAL.
    pc_ok = 'X'.
    RETURN.
  ENDIF.

  IF lv_c CO '0123456789.-'.
    TRY.
        pc_out = lv_c.
        pc_ok  = 'X'.
      CATCH cx_sy_conversion_no_number.
        CLEAR pc_ok.
    ENDTRY.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  ALPHA_IN    (leading-zero conversion)
*&---------------------------------------------------------------------*
FORM alpha_in CHANGING pc_val TYPE any.
  CALL FUNCTION 'CONVERSION_EXIT_ALPHA_INPUT'
    EXPORTING
      input  = pc_val
    IMPORTING
      output = pc_val.
ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  RESOLVE_LC_NUMBER
*&      Files 2/3/4 may give either the internal LC number or the
*&      external (bank) LC number. This returns the internal number to
*&      work with: the given one if filled, otherwise looked up from
*&      LCDOCNO on the latest active version of that LC.
*&---------------------------------------------------------------------*
FORM resolve_lc_number USING    pv_bukrs    TYPE any
                                pv_lcintnum TYPE any
                                pv_lcdocno  TYPE any
                       CHANGING pc_lcintnum TYPE any.

  DATA: lv_found TYPE zicg_ta_mmlcappl-lcintnum.

  CLEAR pc_lcintnum.

  IF pv_lcintnum IS NOT INITIAL.
    pc_lcintnum = pv_lcintnum.
    PERFORM map_lc_number CHANGING pc_lcintnum.     "this line is new added - 12.12.2026 legacy no. -> new no.
    RETURN.
  ENDIF.

  CHECK pv_lcdocno IS NOT INITIAL.

  SELECT lcintnum UP TO 1 ROWS FROM zicg_ta_mmlcappl INTO lv_found
    WHERE bukrs   = pv_bukrs
      AND lcdocno = pv_lcdocno
      AND status  = 'X'
    ORDER BY lcintnum.
  ENDSELECT.

  IF sy-subrc = 0.
    pc_lcintnum = lv_found.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  MAP_LC_NUMBER               "this FORM is new added - 12.12.2026
*&      Legacy LC no. of File 1 -> LC no. it got in SAP in this run
*&      (only differs when P_KEEPN is off). Unknown no. = unchanged.
*&---------------------------------------------------------------------*
FORM map_lc_number CHANGING pc_lcintnum TYPE any.

  DATA: ls_map TYPE ty_lcmap,
        lv_old TYPE zicg_ta_mmlcappl-lcintnum.

  lv_old = pc_lcintnum.
  READ TABLE gt_lcmap INTO ls_map WITH TABLE KEY old = lv_old.
  IF sy-subrc = 0.
    pc_lcintnum = ls_map-new.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  GET_PO_USED                 "this FORM is new added - 12.12.2026
*&      PO amount already used by active LCs (STATUS = X) - same rule
*&      as dialog GET_PO_AVAILABLE_BALANCE - plus, in the test run,
*&      what earlier LCs of this file take from the same PO.
*&---------------------------------------------------------------------*
FORM get_po_used USING    pv_ebeln TYPE any
                          pv_lcno  TYPE any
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
    WHERE ebeln    = pv_ebeln
      AND lcintnum <> pv_lcno.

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

  IF p_test = 'X'.
    READ TABLE gt_po_use INTO ls_use WITH KEY ebeln = pv_ebeln.
    IF sy-subrc = 0.
      pc_used = pc_used + ls_use-amount.
    ENDIF.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  READ_FILE   (generic tab-delimited reader)
*&      Maps file columns to structure components strictly by POSITION.
*&      Trailing helper fields (like SEQ) that have no matching file
*&      column are left initial, which is exactly what we want.
*&      Rows 1 and 2 are header lines (technical name / description)
*&      and are both skipped.
*&---------------------------------------------------------------------*
FORM read_file USING    pv_path TYPE localfile
               CHANGING ct_data TYPE STANDARD TABLE.

  DATA: lt_raw  TYPE TABLE OF string,
        lv_line TYPE string,
        lv_idx  TYPE i,
        lv_i    TYPE i,
        lv_str  TYPE string.

  DATA: lt_cells TYPE TABLE OF string,
        lv_cell  TYPE string,
        lv_skip  TYPE c.                                  "this line is new added - 12.12.2026

  FIELD-SYMBOLS: <ls_row> TYPE any,
                 <lv_fld> TYPE any.

  CHECK pv_path IS NOT INITIAL.
  REFRESH ct_data.

  lv_str = pv_path.

  CALL METHOD cl_gui_frontend_services=>gui_upload
    EXPORTING
      filename                = lv_str
      filetype                = 'ASC'
    CHANGING
      data_tab                = lt_raw
    EXCEPTIONS
      file_open_error         = 1
      file_read_error         = 2
      OTHERS                  = 19.

  IF sy-subrc <> 0.
    PERFORM add_log USING 'FILE' 0 pv_path space c_err
                          'File could not be read - check the path'.
    RETURN.
  ENDIF.

  LOOP AT lt_raw INTO lv_line.
    lv_idx = sy-tabix.
*    CHECK lv_idx > 1.                  "row 1 = header line, skip     "this line is changed - 12.12.2026
    CHECK lv_idx > 2.                  "rows 1 + 2 = header lines (technical name / description), skip
    CHECK lv_line IS NOT INITIAL.

*    APPEND INITIAL LINE TO ct_data ASSIGNING <ls_row>.        "this line is moved down - 12.12.2026

    REFRESH lt_cells.
    SPLIT lv_line AT c_tab INTO TABLE lt_cells.

*   this block is new added - 12.12.2026 - yellow example rows of the Excel
*   template (LC no. starts with SAMPLE) are never loaded
    CLEAR lv_skip.
    LOOP AT lt_cells INTO lv_cell TO 2.
      CONDENSE lv_cell.
      TRANSLATE lv_cell TO UPPER CASE.
      IF lv_cell CP 'SAMPLE*'.
        lv_skip = 'X'.
      ENDIF.
    ENDLOOP.
    CHECK lv_skip IS INITIAL.
    APPEND INITIAL LINE TO ct_data ASSIGNING <ls_row>.
*   end of new block

    lv_i = 1.
    DO.
      ASSIGN COMPONENT lv_i OF STRUCTURE <ls_row> TO <lv_fld>.
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
      CLEAR lv_cell.
      READ TABLE lt_cells INTO lv_cell INDEX lv_i.
      IF sy-subrc = 0.
        CONDENSE lv_cell.
        <lv_fld> = lv_cell.
      ENDIF.
      lv_i = lv_i + 1.
    ENDDO.
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  BUILD_ADDRESS_TEXT
*&      Same single-line address build as FORM BUILD_ADDRESS_TEXT in
*&      ZICG_PRG_APLC_008_F01, so derived parties read identically.
*&---------------------------------------------------------------------*
FORM build_address_text USING    pv_adrnr TYPE any
                        CHANGING pc_text  TYPE any.

  DATA: ls_adrc TYPE adrc,
        lv_land TYPE c LENGTH 50.

  CLEAR pc_text.
  CHECK pv_adrnr IS NOT INITIAL.

  SELECT SINGLE * FROM adrc INTO ls_adrc
    WHERE addrnumber = pv_adrnr
      AND date_from <= sy-datum
      AND date_to   >= sy-datum.

  CHECK sy-subrc = 0.

  PERFORM append_part USING ls_adrc-street     CHANGING pc_text.
  PERFORM append_part USING ls_adrc-str_suppl1 CHANGING pc_text.
  PERFORM append_part USING ls_adrc-city2      CHANGING pc_text.
  PERFORM append_part USING ls_adrc-city1      CHANGING pc_text.
  PERFORM append_part USING ls_adrc-post_code1 CHANGING pc_text.

  IF ls_adrc-region IS NOT INITIAL.
    CLEAR lv_land.
    SELECT SINGLE bezei FROM t005u INTO lv_land
      WHERE spras = sy-langu
        AND land1 = ls_adrc-country
        AND bland = ls_adrc-region.
    IF sy-subrc = 0.
      PERFORM append_part USING lv_land CHANGING pc_text.
    ELSE.
      PERFORM append_part USING ls_adrc-region CHANGING pc_text.
    ENDIF.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  APPEND_PART
*&---------------------------------------------------------------------*
FORM append_part USING    pv_part TYPE any
                 CHANGING pc_text TYPE any.

  DATA: lv_part TYPE c LENGTH 60,
        lv_work TYPE c LENGTH 250.

  lv_part = pv_part.
  CONDENSE lv_part.
  CHECK lv_part IS NOT INITIAL.

  lv_work = pc_text.
  IF lv_work IS INITIAL.
    lv_work = lv_part.
  ELSE.
    CONCATENATE lv_work lv_part INTO lv_work SEPARATED BY ', '.
  ENDIF.
  pc_text = lv_work.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  DERIVE_LC_FROM_PO
*&      Fills every blank header field of one File-1 row from the PO,
*&      the vendor master, the company code and the PO plant - exactly
*&      the same sources MODULE GET_PODET and FORM AUTOFILL_LC_PARTIES
*&      use on screen 100. A column that already has a value in the
*&      file is never overwritten, so the file always wins.
*&---------------------------------------------------------------------*
FORM derive_lc_from_po CHANGING cs_f TYPE ty_f_lc.

  DATA: ls_ekko  TYPE ekko,
        lv_werks TYPE ekpo-werks,
        lv_adrnr TYPE adrnr,
        lv_name  TYPE c LENGTH 60,
        lv_addr  TYPE c LENGTH 250,
        lv_txz01 TYPE ekpo-txz01,
        lv_netwr TYPE ekpo-netwr,
        lv_kdate TYPE ekko-kdate,
        lv_char  TYPE c LENGTH 25,
        lv_dat   TYPE d,
        lv_datc  TYPE c LENGTH 10.

  CHECK p_deriv = 'X'.
  CHECK cs_f-ebeln IS NOT INITIAL.

  CLEAR ls_ekko.
  SELECT SINGLE * FROM ekko INTO ls_ekko WHERE ebeln = cs_f-ebeln.
  CHECK sy-subrc = 0.

* ---------- straight from the PO header ----------
  IF cs_f-bukrs IS INITIAL.
    cs_f-bukrs = ls_ekko-bukrs.
  ENDIF.
  IF cs_f-lifnr IS INITIAL.
    cs_f-lifnr = ls_ekko-lifnr.
  ENDIF.
  IF cs_f-waers IS INITIAL.
    cs_f-waers = ls_ekko-waers.
  ENDIF.
  IF cs_f-item_waers IS INITIAL.
    cs_f-item_waers = ls_ekko-waers.
  ENDIF.
  IF cs_f-zterm IS INITIAL.
    cs_f-zterm = ls_ekko-zterm.
  ENDIF.
  IF cs_f-inco1 IS INITIAL.
    cs_f-inco1 = ls_ekko-inco1.
  ENDIF.

  IF cs_f-wkurs IS INITIAL AND ls_ekko-wkurs IS NOT INITIAL.
    CLEAR lv_char.
    WRITE ls_ekko-wkurs TO lv_char LEFT-JUSTIFIED.
    CONDENSE lv_char NO-GAPS.
    cs_f-wkurs = lv_char.
  ENDIF.

  IF cs_f-aedat IS INITIAL AND ls_ekko-bedat IS NOT INITIAL.
    CLEAR lv_datc.
    WRITE ls_ekko-bedat TO lv_datc DD/MM/YYYY.
    REPLACE ALL OCCURRENCES OF '/' IN lv_datc WITH '.'.
    cs_f-aedat = lv_datc.
  ENDIF.

* ---------- PO total value ----------
  IF cs_f-poval IS INITIAL.
    CLEAR lv_netwr.
    SELECT SUM( netwr ) FROM ekpo INTO lv_netwr
      WHERE ebeln = cs_f-ebeln
        AND loekz = space.
    IF lv_netwr IS NOT INITIAL.
      CLEAR lv_char.
      WRITE lv_netwr TO lv_char LEFT-JUSTIFIED NO-GROUPING.
      CONDENSE lv_char NO-GAPS.
      cs_f-poval = lv_char.
    ENDIF.
  ENDIF.

* ---------- material description : 1st item of the PO ----------
  IF cs_f-maktx IS INITIAL.
    CLEAR lv_txz01.
    SELECT txz01 UP TO 1 ROWS FROM ekpo INTO lv_txz01
      WHERE ebeln = cs_f-ebeln
        AND loekz = space
      ORDER BY ebelp.
    ENDSELECT.
    IF lv_txz01 IS NOT INITIAL.
      cs_f-maktx = lv_txz01.
    ENDIF.
  ENDIF.

* ---------- shipment / negotiation / expiry dates ----------
* Screen logic: LASTSHIP comes from the contract's KDATE when the PO
* references a contract; LASTNEGO = LASTSHIP + 21; EXPDATE likewise.
  IF cs_f-lastship IS INITIAL.
    CLEAR lv_kdate.
    SELECT SINGLE b~kdate FROM ekpo AS a
      INNER JOIN ekko AS b ON b~ebeln = a~konnr
      INTO lv_kdate
      WHERE a~ebeln = cs_f-ebeln
        AND a~konnr <> space.
    IF lv_kdate IS NOT INITIAL.
      CLEAR lv_datc.
      WRITE lv_kdate TO lv_datc DD/MM/YYYY.
      REPLACE ALL OCCURRENCES OF '/' IN lv_datc WITH '.'.
      cs_f-lastship = lv_datc.
    ENDIF.
  ENDIF.

  IF cs_f-lastship IS NOT INITIAL.
    CLEAR: lv_dat, lv_datc.
    PERFORM conv_date USING cs_f-lastship CHANGING lv_dat lv_char.
    IF lv_dat IS NOT INITIAL.
      IF cs_f-lastnego IS INITIAL.
        lv_dat = lv_dat + 21.
        WRITE lv_dat TO lv_datc DD/MM/YYYY.
        REPLACE ALL OCCURRENCES OF '/' IN lv_datc WITH '.'.
        cs_f-lastnego = lv_datc.
        lv_dat = lv_dat - 21.
      ENDIF.
      IF cs_f-expdate IS INITIAL.
        lv_dat = lv_dat + 21.
        CLEAR lv_datc.
        WRITE lv_dat TO lv_datc DD/MM/YYYY.
        REPLACE ALL OCCURRENCES OF '/' IN lv_datc WITH '.'.
        cs_f-expdate = lv_datc.
      ENDIF.
    ENDIF.
  ENDIF.

* ---------- 50. APPLICANT : company code ----------
  IF cs_f-applicant IS INITIAL AND cs_f-bukrs IS NOT INITIAL.
    CLEAR: lv_adrnr, lv_name, lv_addr.
    SELECT SINGLE butxt adrnr FROM t001 INTO (lv_name, lv_adrnr)
      WHERE bukrs = cs_f-bukrs.
    IF sy-subrc = 0.
      PERFORM build_address_text USING lv_adrnr CHANGING lv_addr.
      IF lv_addr IS INITIAL.
        cs_f-applicant = lv_name.
      ELSE.
        CONCATENATE lv_name lv_addr INTO cs_f-applicant SEPARATED BY ', '.
      ENDIF.
    ENDIF.
  ENDIF.

* ---------- CONSIGNEE / 44B SHIPMENT TO : plant of the PO ----------
  CLEAR lv_werks.
  SELECT werks UP TO 1 ROWS FROM ekpo INTO lv_werks
    WHERE ebeln = cs_f-ebeln
      AND loekz = space
    ORDER BY ebelp.
  ENDSELECT.

  IF lv_werks IS NOT INITIAL.
    CLEAR: lv_adrnr, lv_name, lv_addr.
    SELECT SINGLE name1 adrnr FROM t001w INTO (lv_name, lv_adrnr)
      WHERE werks = lv_werks.
    IF sy-subrc = 0.
      IF cs_f-consignee IS INITIAL.
        PERFORM build_address_text USING lv_adrnr CHANGING lv_addr.
        IF lv_addr IS INITIAL.
          cs_f-consignee = lv_name.
        ELSE.
          CONCATENATE lv_name lv_addr INTO cs_f-consignee SEPARATED BY ', '.
        ENDIF.
      ENDIF.
      IF cs_f-shimpent_to IS INITIAL.
        cs_f-shimpent_to = lv_name.
      ENDIF.
    ENDIF.
  ENDIF.

* ---------- 59. BENEFICIARY : vendor master ----------
  IF cs_f-beneficiary IS INITIAL AND cs_f-lifnr IS NOT INITIAL.
    CLEAR: lv_adrnr, lv_name, lv_addr.
    SELECT SINGLE name1 adrnr FROM lfa1 INTO (lv_name, lv_adrnr)
      WHERE lifnr = cs_f-lifnr.
    IF sy-subrc = 0.
      PERFORM build_address_text USING lv_adrnr CHANGING lv_addr.
      IF lv_addr IS INITIAL.
        cs_f-beneficiary = lv_name.
      ELSE.
        CONCATENATE lv_name lv_addr INTO cs_f-beneficiary SEPARATED BY ', '.
      ENDIF.
    ENDIF.
  ENDIF.

* ---------- fiscal year ----------
  IF cs_f-gjahr IS INITIAL AND cs_f-bukrs IS NOT INITIAL.
    DATA: lv_gjahr TYPE bkpf-gjahr.
    CLEAR lv_gjahr.
*   this block is changed - 12.12.2026 - FY of the LC Date (else External
*   LC Date), today only when both are blank
    DATA: lv_fy_dt TYPE d,
          lv_fy_ok TYPE c.
    CLEAR: lv_fy_dt, lv_fy_ok.
    PERFORM conv_date USING cs_f-lcintdt CHANGING lv_fy_dt lv_fy_ok.
    IF lv_fy_dt IS INITIAL.
      PERFORM conv_date USING cs_f-lcdocdt CHANGING lv_fy_dt lv_fy_ok.
    ENDIF.
    IF lv_fy_dt IS INITIAL.
      lv_fy_dt = sy-datum.
    ENDIF.
    CALL FUNCTION 'FTI_FISCAL_YEAR_MONTH_GET'
      EXPORTING
        i_bukrs = cs_f-bukrs
        i_budat = lv_fy_dt
      IMPORTING
        e_gjahr = lv_gjahr.
    IF lv_gjahr IS NOT INITIAL.
      cs_f-gjahr = lv_gjahr.
    ENDIF.
  ENDIF.

* ---------- fixed screen defaults (MODULE INIT_FIELDVALUES) ----------
  IF cs_f-lc_category IS INITIAL.
    cs_f-lc_category = 'DOM'.
  ENDIF.
  IF cs_f-nature_of_lc IS INITIAL.
    cs_f-nature_of_lc = 'IREV'.
  ENDIF.
  IF cs_f-partship IS INITIAL.
    cs_f-partship = 'NA'.
  ENDIF.
  IF cs_f-tranship IS INITIAL.
    cs_f-tranship = 'NA'.
  ENDIF.
  IF cs_f-shimpent_from IS INITIAL.
    cs_f-shimpent_from = 'ANYWHERE IN INDIA'.
  ENDIF.
  IF cs_f-var_in_lc_amt IS INITIAL.
    cs_f-var_in_lc_amt = 'NA'.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  PROCESS_LC_FLAT
*&      File 1 : LC header + PO items + vendor bank, all in one file.
*&      Header (and vendor bank / terms) is read ONCE per LC, from the
*&      first row seen for that LC number; every row is a PO item.
*&---------------------------------------------------------------------*
FORM process_lc_flat.

  DATA: ls_f         TYPE ty_f_lc,
        ls_db        TYPE zicg_ta_mmlcappl,
        ls_itm       TYPE zicg_ta_lcap_trn,
        ls_bnk       TYPE zicg_ven_bnk_dtl,
        lv_row       TYPE i,
        lv_ok        TYPE c,
        lv_cur_ok    TYPE c,
        lv_exist     TYPE i,
        lv_new       TYPE zicg_ta_mmlcappl-lcintnum,
        lv_txt       TYPE c LENGTH 200,
        lv_seq       TYPE i,
        lv_hbk_cnt   TYPE i,
        lv_hbk_miss  TYPE c,
        lv_docno_cnt TYPE i,
        lv_docno_dup TYPE c,
        lv_t001      TYPE i,
        lv_lfa1      TYPE i,
        lv_prev_lc   TYPE c LENGTH 10.

* this block is new added - 12.12.2026
  DATA: ls_fh        TYPE ty_f_lc,                       "first row of the LC (header values for every PO line)
        ls_map       TYPE ty_lcmap,
        ls_use       TYPE ty_po_use,
        lv_zno       TYPE i,
        lv_docno     TYPE zicg_ta_mmlcappl-lcdocno,
        lv_docno_fl  TYPE c,
        lv_po_txt    TYPE c LENGTH 200,
        lv_nr        TYPE inri-nrrangenr,
        lv_d         TYPE d,
        lv_ok2       TYPE c.
* end of new block

  FIELD-SYMBOLS: <fs_lc> TYPE ty_f_lc.

  CHECK gt_f_lc IS NOT INITIAL.

* ---- stable row sequence, so PO order within an LC survives the sort,
*      and PO-derived values are filled in before any grouping ----
  LOOP AT gt_f_lc ASSIGNING <fs_lc>.
    lv_seq = lv_seq + 1.
    <fs_lc>-seq = lv_seq.
    PERFORM alpha_in CHANGING <fs_lc>-lcintnum.
    PERFORM alpha_in CHANGING <fs_lc>-lifnr.
    PERFORM alpha_in CHANGING <fs_lc>-ebeln.
    PERFORM derive_lc_from_po CHANGING <fs_lc>.
  ENDLOOP.

  SORT gt_f_lc BY bukrs lcintnum seq.

* this block is new added - 12.12.2026
* codes in upper case, and ZEILE blank = 1, 2, 3 ... per LC (blank ZEILE
* gave a duplicate key on the 2nd PO of the same LC)
  CLEAR: lv_prev_lc, lv_zno.
  LOOP AT gt_f_lc ASSIGNING <fs_lc>.
    TRANSLATE: <fs_lc>-lc_category TO UPPER CASE,
               <fs_lc>-lctype      TO UPPER CASE,
               <fs_lc>-partship    TO UPPER CASE,
               <fs_lc>-tranship    TO UPPER CASE,
               <fs_lc>-lcreason    TO UPPER CASE,
               <fs_lc>-vertical    TO UPPER CASE,
               <fs_lc>-hbkid       TO UPPER CASE.
    IF <fs_lc>-lcintnum <> lv_prev_lc.
      lv_prev_lc = <fs_lc>-lcintnum.
      CLEAR lv_zno.
    ENDIF.
    lv_zno = lv_zno + 1.
    IF <fs_lc>-zeile IS INITIAL.
      <fs_lc>-zeile = lv_zno.
      CONDENSE <fs_lc>-zeile.
    ENDIF.
  ENDLOOP.
  CLEAR lv_prev_lc.
* end of new block

   LOOP AT gt_f_lc INTO ls_f.
    lv_row = ls_f-seq.

*   ---- skip fully blank/junk rows (no LCINTNUM, no EBELN, no amount) ----
    IF ls_f-lcintnum IS INITIAL AND ls_f-ebeln IS INITIAL AND ls_f-lcamt IS INITIAL.
      PERFORM add_log USING 'LC ITEM' lv_row space space c_warn
                            'Blank row in file - skipped (no LCINTNUM/EBELN/LCAMT)'.
      CONTINUE.
    ENDIF.

*   =====================================================================
*   HEADER - only on the first row of each LC.
*   A manual control break is used instead of AT NEW / ENDAT on purpose:
*   inside an AT NEW block ABAP fills every component to the RIGHT of
*   the control level with asterisks, which would wreck HBKID, BUKRS,
*   the amounts and every terms & conditions column we need here.
*   =====================================================================
    IF ls_f-lcintnum <> lv_prev_lc.
      lv_prev_lc = ls_f-lcintnum.
      CLEAR: ls_db, lv_txt.
      CLEAR lv_cur_ok.

*     -- precompute EXISTS-style checks as flags --
      CLEAR: lv_hbk_miss, lv_docno_dup.
      ls_fh = ls_f.                                     "this line is new added - 12.12.2026

*     this block is new added - 12.12.2026 - same External LC No. on 2 LCs of the file
      CLEAR lv_docno_fl.
      IF ls_f-lcdocno IS NOT INITIAL.
        lv_docno = ls_f-lcdocno.
        INSERT lv_docno INTO TABLE gt_docno.
        IF sy-subrc <> 0.
          lv_docno_fl = 'X'.
        ENDIF.
      ENDIF.

*     this line is new added - 12.12.2026 - all PO rows of this LC checked together
      PERFORM check_lc_pos USING ls_f CHANGING lv_po_txt.

      IF ls_f-hbkid IS NOT INITIAL.
        CLEAR lv_hbk_cnt.
        SELECT SINGLE COUNT(*) FROM t012 INTO lv_hbk_cnt
          WHERE bukrs = ls_f-bukrs AND hbkid = ls_f-hbkid.
        IF lv_hbk_cnt = 0.
          lv_hbk_miss = 'X'.
        ENDIF.
      ENDIF.

      IF ls_f-lcdocno IS NOT INITIAL.
        CLEAR lv_docno_cnt.
        SELECT SINGLE COUNT(*) FROM zicg_ta_mmlcappl INTO lv_docno_cnt
          WHERE bukrs = ls_f-bukrs AND lcdocno = ls_f-lcdocno
            AND status = 'X'.
        IF lv_docno_cnt > 0.
          lv_docno_dup = 'X'.
        ENDIF.
      ENDIF.

      IF ls_f-lcintnum IS INITIAL.
        PERFORM add_log USING 'LC HEADER' lv_row space space c_err
                              'Internal LC No. is blank'.

      ELSEIF ls_f-bukrs <> p_bukrs.
        PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                              'Company Code does not match the selection screen'.

      ELSE.
        CLEAR lv_t001.
        SELECT SINGLE COUNT(*) FROM t001 INTO lv_t001
          WHERE bukrs = ls_f-bukrs.
        IF lv_t001 = 0.
          PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                'Company Code does not exist'.

        ELSE.
          CLEAR lv_lfa1.
          SELECT SINGLE COUNT(*) FROM lfa1 INTO lv_lfa1
            WHERE lifnr = ls_f-lifnr.
          IF lv_lfa1 = 0.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  'Vendor does not exist in LFA1'.

          ELSEIF ls_f-vertical IS INITIAL.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  'Vertical is blank - it cannot be derived from the PO'.

          ELSEIF ls_f-hbkid IS INITIAL.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  'House Bank is blank - it cannot be derived from the PO'.

          ELSEIF lv_hbk_miss = 'X'.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  'House Bank not maintained for this Company Code'.

          ELSEIF ls_f-lc_category <> 'DOM' AND ls_f-lc_category <> 'FRGN'.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  'LC Category must be DOM or FRGN'.

          ELSEIF ls_f-lc_status <> c_lc_live AND ls_f-lc_status <> c_lc_compl.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  'LC Status for legacy data must be 99 (Live) or 97 (Closed)'.

*         this block is new added - 12.12.2026 - mandatory fields / closure / PO checks
          ELSEIF ls_f-lcdocno IS INITIAL OR ls_f-lcdocdt IS INITIAL.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  'External LC No. and External LC Date are mandatory'.

          ELSEIF lv_docno_fl = 'X'.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum ls_f-lcdocno c_err
                                  'Same External LC No. given for two LCs in the file'.

          ELSEIF ls_f-lastship IS INITIAL.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  '44C Latest Shipment Date is blank (and no contract date on the PO)'.

          ELSEIF ls_f-lctype <> 'U' AND ls_f-lctype <> 'S'.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  'Type of LC must be U (Usance) or S (Sight)'.

          ELSEIF ls_f-lc_status = c_lc_compl AND ls_f-lcclose IS INITIAL.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  'LC Close Date (LCCLOSE) is mandatory for a Closed LC (97)'.

          ELSEIF ls_f-lc_status = c_lc_compl
             AND ( ls_f-lcreason IS INITIAL OR ls_f-lcreason NA 'NECBO' ).
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  'Close Reason must be N / E / C / B / O for a Closed LC (97)'.

          ELSEIF ls_f-lc_status = c_lc_compl AND ls_f-lcreason = 'O' AND ls_f-lcothrsn IS INITIAL.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                  'Other Close Reason is mandatory when Close Reason = O'.

          ELSEIF lv_po_txt IS NOT INITIAL.
            PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err lv_po_txt.
*         end of new block

          ELSE.
            CLEAR lv_exist.
            SELECT SINGLE COUNT(*) FROM zicg_ta_mmlcappl INTO lv_exist
              WHERE bukrs = ls_f-bukrs AND lcintnum = ls_f-lcintnum
                AND gjahr = ls_f-gjahr.
            IF lv_exist > 0.
              PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_warn
                                    'LC already exists in the table - row skipped'.

            ELSEIF ls_f-lcdocno IS NOT INITIAL AND lv_docno_dup = 'X'.
              PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum ls_f-lcdocno c_err
                                    'External LC Number already used by another LC'.

            ELSE.
*             ========== STEP 1 : identification ==========
              ls_db-bukrs        = ls_f-bukrs.
              ls_db-gjahr        = ls_f-gjahr.
              ls_db-lcdocno      = ls_f-lcdocno.
              ls_db-lc_category  = ls_f-lc_category.
              ls_db-nature_of_lc = ls_f-nature_of_lc.
              ls_db-lc_status    = ls_f-lc_status.
              ls_db-versb        = '00'.
              ls_db-status       = 'X'.
              ls_db-rel_seq      = c_fin_lvl.
              ls_db-nxt_seq      = c_fin_lvl.
*              CLEAR ls_db-lc_zzverty.                         "this line is changed - 12.12.2026
*             this block is new added - 12.12.2026 - same as dialog Accept / Closure
              ls_db-zzpostfin_clr = 'X'.
              IF ls_db-lc_status = c_lc_compl.
                ls_db-lc_zzverty = 'C'.
                ls_db-lcreason   = ls_f-lcreason.
                ls_db-lcothrsn   = ls_f-lcothrsn.
              ELSE.
                CLEAR ls_db-lc_zzverty.
                IF ls_f-lcclose IS NOT INITIAL OR ls_f-lcreason IS NOT INITIAL.
                  PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum 'LCCLOSE' c_warn
                                        'Close Date / Reason given for a Live LC (99) - ignored'.
                ENDIF.
              ENDIF.
              ls_db-acctyp = ls_f-acctyp.
              PERFORM conv_amt USING ls_f-zzusnc_days CHANGING ls_db-zzusnc_days lv_ok2.
              IF ls_f-lctype = 'U' AND ls_db-zzusnc_days IS INITIAL.
                PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum 'ZZUSNC_DAYS' c_warn
                                      'Usance Period (days) blank for a Usance LC - BoE due date needs it'.
              ENDIF.
              IF ls_db-acctyp IS INITIAL.
                PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum 'ACCTYP' c_warn
                                      'CC Account No. blank - needed in the bank letter of an Amendment'.
              ENDIF.
              ls_db-ebeln = ls_f-ebeln.                                   "first PO
              PERFORM conv_date USING ls_f-lastship CHANGING ls_db-latest_ship_date lv_ok2.
*             end of new block

*             ========== STEP 3 : master / parties ==========
              ls_db-lifnr               = ls_f-lifnr.
              ls_db-vertical            = ls_f-vertical.
              ls_db-hbkid               = ls_f-hbkid.
              ls_db-hktid               = ls_f-hktid.
              ls_db-waers               = ls_f-waers.
              ls_db-incoterms           = ls_f-inco1.        "this line is new added - header field is INCOTERMS (confirmed via F1), item field is INCO1; without this the Incoterms box on screen 100 stays blank
              ls_db-place_of_expiry     = ls_f-place_of_expiry.
              ls_db-applicant           = ls_f-applicant.
              ls_db-consignee           = ls_f-consignee.
              ls_db-beneficiary         = ls_f-beneficiary.
              ls_db-beneficiary_contact = ls_f-beneficiary_contact.

*             ========== STEP 5 : terms & conditions ==========
              ls_db-var_in_lc_amt     = ls_f-var_in_lc_amt.
              ls_db-credit_avl_by     = ls_f-credit_avl_by.
              ls_db-credit_mode       = ls_f-credit_mode.
              ls_db-usance_drafts     = ls_f-usance_drafts.
              ls_db-drafts_drawn      = ls_f-drafts_drawn.
              ls_db-deferred_payment  = ls_f-deferred_payment.
              ls_db-shimpent_from     = ls_f-shimpent_from.
              ls_db-shimpent_to       = ls_f-shimpent_to.
              ls_db-desc_of_goods     = ls_f-desc_of_goods.
              ls_db-addi_cond1        = ls_f-addi_cond1.
              ls_db-addi_cond2        = ls_f-addi_cond2.
              ls_db-charges           = ls_f-charges.
              ls_db-doc_present       = ls_f-doc_present.
              ls_db-confirm_inst      = ls_f-confirm_inst.
              ls_db-credit_to_advised = ls_f-credit_to_advised.
              ls_db-instruc_for_bnk   = ls_f-instruc_for_bnk.
              ls_db-amt_in_word       = ls_f-amt_in_word.

              IF ls_f-ernam IS NOT INITIAL.
                ls_db-ernam = ls_f-ernam.
              ELSE.
                ls_db-ernam = sy-uname.
              ENDIF.

*             ========== dates ==========
              PERFORM conv_date USING ls_f-lcintdt CHANGING ls_db-lcintdt lv_ok.
              IF lv_ok IS INITIAL.
                PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                      'LC Date is not in DD.MM.YYYY format'.
              ENDIF.

              IF lv_ok = 'X'.
                PERFORM conv_date USING ls_f-lcdocdt CHANGING ls_db-lcdocdt lv_ok.
                IF lv_ok IS INITIAL.
                  PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                        'External LC Date is not in DD.MM.YYYY format'.
                ENDIF.
              ENDIF.

              IF lv_ok = 'X'.
                PERFORM conv_date USING ls_f-expdate CHANGING ls_db-expdate lv_ok.
                IF lv_ok IS INITIAL.
                  PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                        'Date of Expiry is not in DD.MM.YYYY format'.
                ELSEIF ls_db-expdate IS NOT INITIAL AND ls_db-lcintdt IS NOT INITIAL
                   AND ls_db-expdate <= ls_db-lcintdt.
                  PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                        'Date of Expiry is not later than the LC Date'.
                  CLEAR lv_ok.
                ENDIF.
              ENDIF.

*             this block is new added - 12.12.2026 - LC Close Date of a Closed LC
              IF lv_ok = 'X' AND ls_db-lc_status = c_lc_compl.
                PERFORM conv_date USING ls_f-lcclose CHANGING ls_db-lcclose lv_ok.
                IF lv_ok IS INITIAL.
                  PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum 'LCCLOSE' c_err
                                        'LC Close Date is not in DD.MM.YYYY format'.
                ELSEIF ls_db-lcintdt IS NOT INITIAL AND ls_db-lcclose < ls_db-lcintdt.
                  PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum 'LCCLOSE' c_err
                                        'LC Close Date is before the LC Date'.
                  CLEAR lv_ok.
                ENDIF.
              ENDIF.
*             end of new block

*             ========== STEP 4 : amounts, taken as given ==========
              IF lv_ok = 'X'.
                PERFORM conv_amt USING ls_f-wkurs     CHANGING ls_db-wkurs     lv_ok.
                PERFORM conv_amt USING ls_f-lcbnkamt  CHANGING ls_db-lcbnkamt  lv_ok.
                PERFORM conv_amt USING ls_f-lcrealamt CHANGING ls_db-lcrealamt lv_ok.

                IF lv_ok IS INITIAL OR ls_db-lcrealamt <= 0.
                  PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                        'Final LC Amount is blank, zero or not a valid number'.
                  CLEAR lv_ok.
                ELSEIF ls_f-lc_category = 'FRGN' AND ls_db-wkurs <= 0.
                  PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                        'Exchange Rate is mandatory for a Foreign LC'.
                  CLEAR lv_ok.
                ELSE.
                  PERFORM conv_amt USING ls_f-amt_of_material    CHANGING ls_db-amt_of_material    lv_ok.
                  PERFORM conv_amt USING ls_f-cgst               CHANGING ls_db-cgst               lv_ok.
                  PERFORM conv_amt USING ls_f-sgst               CHANGING ls_db-sgst               lv_ok.
                  PERFORM conv_amt USING ls_f-igst               CHANGING ls_db-igst               lv_ok.
                  PERFORM conv_amt USING ls_f-add_gst            CHANGING ls_db-add_gst            lv_ok.
                  PERFORM conv_amt USING ls_f-sub_total          CHANGING ls_db-sub_total          lv_ok.
                  PERFORM conv_amt USING ls_f-less_tds           CHANGING ls_db-less_tds           lv_ok.
                  PERFORM conv_amt USING ls_f-amt_adv_minus      CHANGING ls_db-amt_adv_minus      lv_ok.
                  PERFORM conv_amt USING ls_f-balance_amt        CHANGING ls_db-balance_amt        lv_ok.
                  PERFORM conv_amt USING ls_f-add_interest       CHANGING ls_db-add_interest       lv_ok.
                  PERFORM conv_amt USING ls_f-interest_day       CHANGING ls_db-interest_day       lv_ok.
                  PERFORM conv_amt USING ls_f-added_interest_amt CHANGING ls_db-added_interest_amt lv_ok.
                  PERFORM conv_amt USING ls_f-add_gst_interest   CHANGING ls_db-add_gst_interest   lv_ok.
                  PERFORM conv_amt USING ls_f-debit_note         CHANGING ls_db-debit_note         lv_ok.
                  PERFORM conv_amt USING ls_f-less_tds_10        CHANGING ls_db-less_tds_10        lv_ok.
                  PERFORM conv_amt USING ls_f-total_interest     CHANGING ls_db-total_interest     lv_ok.
                  PERFORM conv_amt USING ls_f-amt_of_lc          CHANGING ls_db-amt_of_lc          lv_ok.
                  PERFORM conv_amt USING ls_f-utilamnt           CHANGING ls_db-utilamnt           lv_ok.

*                 INR equivalent is the only value we fall back on,
*                 because every report filters on it
                  IF ls_db-utilamnt IS INITIAL.
                    IF ls_db-wkurs > 0.
                      ls_db-utilamnt = ls_db-lcrealamt * ls_db-wkurs.
                    ELSE.
                      ls_db-utilamnt = ls_db-lcrealamt.
                    ENDIF.
                  ENDIF.
                  lv_ok = 'X'.
                ENDIF.
              ENDIF.

*             this block is new added - 12.12.2026 - LC Date blank = External LC Date,
*             requested by / on like the dialog
              IF lv_ok = 'X'.
                IF ls_db-lcintdt IS INITIAL.
                  ls_db-lcintdt = ls_db-lcdocdt.
                ENDIF.
                IF ls_db-lcdocdt < ls_db-lcintdt.
                  PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum 'LCDOCDT' c_warn
                                        'External LC Date is before the LC Date - Accept in dialog would refuse this'.
                ENDIF.
                ls_db-zzreqby = ls_db-ernam.
                ls_db-zzreqdt = ls_db-lcintdt.
              ENDIF.
*             end of new block

*             ========== internal LC number ==========
              IF lv_ok = 'X'.
                IF p_keepn = 'X' OR p_test = 'X'.
                  ls_db-lcintnum = ls_f-lcintnum.
                  IF p_keepn = 'X'.                                       "this line is new added - 12.12.2026
                    PERFORM check_nr_level USING ls_db lv_row.            "this line is new added - 12.12.2026
                  ENDIF.                                                  "this line is new added - 12.12.2026
                ELSE.
                  CLEAR lv_new.
                  lv_nr = ls_db-gjahr+2(2).                                "this line is new added - 12.12.2026 FY interval, same as dialog GET_NEXTNUM
                  CALL FUNCTION 'NUMBER_GET_NEXT'
                    EXPORTING
*                      nr_range_nr = '01'                                 "this line is changed - 12.12.2026
                      nr_range_nr = lv_nr
                      object      = 'ZCS_LCNUM'
                      subobject   = ls_db-bukrs
                    IMPORTING
                      number      = lv_new
                    EXCEPTIONS
                      OTHERS      = 8.
                  IF sy-subrc <> 0 OR lv_new IS INITIAL.
                    PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                          'Number range ZCS_LCNUM failed - LC not created'.
                    CLEAR lv_ok.
                  ELSE.
                    ls_db-lcintnum = lv_new.
                  ENDIF.
                ENDIF.
              ENDIF.

              IF lv_ok = 'X'.
                IF p_test = 'X'.
                  CONCATENATE 'OK - ready to load (legacy no.' ls_f-lcintnum ')'
                         INTO lv_txt SEPARATED BY space.
                  PERFORM add_log USING 'LC HEADER' lv_row ls_db-lcintnum ls_f-lcdocno c_ok lv_txt.
                  lv_cur_ok = 'X'.
                ELSE.
                  INSERT zicg_ta_mmlcappl FROM ls_db.
                  IF sy-subrc = 0.
                    COMMIT WORK.
                    lv_cur_ok = 'X'.
                    CONCATENATE 'LC created:' ls_db-lcintnum INTO lv_txt SEPARATED BY space.
                    PERFORM add_log USING 'LC HEADER' lv_row ls_db-lcintnum ls_f-lcdocno c_ok lv_txt.

*                   ---- vendor bank, only if filled on this first row ----
                    IF ls_f-bank_name IS NOT INITIAL AND ls_f-account_no IS NOT INITIAL.
                      CLEAR ls_bnk.
                      ls_bnk-lcintnum       = ls_db-lcintnum.
                      ls_bnk-bank_name      = ls_f-bank_name.
                      ls_bnk-branch         = ls_f-branch.
                      ls_bnk-account_no     = ls_f-account_no.
                      ls_bnk-ifsc_code      = ls_f-ifsc_code.
                      ls_bnk-swift_code     = ls_f-swift_code.
                      ls_bnk-contact_person = ls_f-contact_person.
                      ls_bnk-contact_number = ls_f-contact_number.
                      ls_bnk-email_id       = ls_f-email_id.
                      INSERT zicg_ven_bnk_dtl FROM ls_bnk.
                      IF sy-subrc = 0.
                        COMMIT WORK.
                        PERFORM add_log USING 'VENDOR BANK' lv_row ls_db-lcintnum ls_f-account_no c_ok
                                              'Vendor bank details loaded'.
                      ELSE.
                        ROLLBACK WORK.
                        PERFORM add_log USING 'VENDOR BANK' lv_row ls_db-lcintnum ls_f-account_no c_err
                                              'INSERT into ZICG_VEN_BNK_DTL failed'.
                      ENDIF.
                    ENDIF.

                  ELSE.
                    ROLLBACK WORK.
                    PERFORM add_log USING 'LC HEADER' lv_row ls_f-lcintnum space c_err
                                          'INSERT into ZICG_TA_MMLCAPPL failed'.
                  ENDIF.
                ENDIF.
              ENDIF.
            ENDIF.
          ENDIF.
        ENDIF.
      ENDIF.

      IF lv_cur_ok = 'X'.
*        APPEND ls_f-lcintnum TO gt_good_lc.                  "this line is changed - 12.12.2026
        APPEND ls_db-lcintnum TO gt_good_lc.                  "LC no. as stored in SAP
*       this block is new added - 12.12.2026 - legacy no. -> SAP no. for items / BoE / FLC / text / files
        CLEAR ls_map.
        ls_map-old = ls_f-lcintnum.
        ls_map-new = ls_db-lcintnum.
        INSERT ls_map INTO TABLE gt_lcmap.
*       end of new block
      ELSE.
        APPEND ls_f-lcintnum TO gt_bad_lc.
      ENDIF.
    ENDIF.

*   =====================================================================
*   PO ITEM - runs for every row (including the header row itself)
*   =====================================================================
    IF lv_cur_ok IS INITIAL.
      PERFORM add_log USING 'LC ITEM' lv_row ls_f-lcintnum ls_f-ebeln c_warn
                            'LC header failed or was skipped - PO item not loaded'.
      CONTINUE.
    ENDIF.

    CLEAR ls_itm.

    IF ls_f-ebeln IS INITIAL.
      PERFORM add_log USING 'LC ITEM' lv_row ls_f-lcintnum space c_err
                            'PO Number is blank'.
      CONTINUE.
    ENDIF.

    CLEAR lv_exist.
    SELECT SINGLE COUNT(*) FROM ekko INTO lv_exist WHERE ebeln = ls_f-ebeln.
    IF lv_exist = 0.
      PERFORM add_log USING 'LC ITEM' lv_row ls_f-lcintnum ls_f-ebeln c_err
                            'PO does not exist in EKKO'.
      CONTINUE.
    ENDIF.

    IF p_test IS INITIAL.
      CLEAR lv_exist.
      SELECT SINGLE COUNT(*) FROM zicg_ta_lcap_trn INTO lv_exist
*        WHERE bukrs = ls_f-bukrs AND lcintnum = ls_f-lcintnum            "this line is changed - 12.12.2026
*          AND gjahr = ls_f-gjahr AND zeile = ls_f-zeile.
        WHERE bukrs = ls_db-bukrs AND lcintnum = ls_db-lcintnum
          AND gjahr = ls_db-gjahr AND zeile = ls_f-zeile.
      IF lv_exist > 0.
        PERFORM add_log USING 'LC ITEM' lv_row ls_f-lcintnum ls_f-ebeln c_warn
                              'Item line already exists - row skipped'.
        CONTINUE.
      ENDIF.
    ENDIF.

*    ls_itm-bukrs     = ls_f-bukrs.                       "this block is changed - 12.12.2026
*    ls_itm-lcintnum  = ls_f-lcintnum.                     "header values + SAP LC no., not the
*    ls_itm-gjahr     = ls_f-gjahr.                        "row's own (row 2 has them blank / derived)
    ls_itm-bukrs     = ls_db-bukrs.
    ls_itm-lcintnum  = ls_db-lcintnum.
    ls_itm-gjahr     = ls_db-gjahr.
*   this block is new added - 12.12.2026 - LC level values only on the first row
    IF ls_f-lctype    IS INITIAL. ls_f-lctype    = ls_fh-lctype.    ENDIF.
    IF ls_f-partship  IS INITIAL. ls_f-partship  = ls_fh-partship.  ENDIF.
    IF ls_f-tranship  IS INITIAL. ls_f-tranship  = ls_fh-tranship.  ENDIF.
    IF ls_f-tolerance IS INITIAL. ls_f-tolerance = ls_fh-tolerance. ENDIF.
    IF ls_f-lastship  IS INITIAL. ls_f-lastship  = ls_fh-lastship.  ENDIF.
    IF ls_f-lastnego  IS INITIAL. ls_f-lastnego  = ls_fh-lastnego.  ENDIF.
*   end of new block
    ls_itm-zeile     = ls_f-zeile.
    ls_itm-ebeln     = ls_f-ebeln.
    ls_itm-waers     = ls_f-item_waers.
    ls_itm-zterm     = ls_f-zterm.
    ls_itm-inco1     = ls_f-inco1.
    ls_itm-lctype    = ls_f-lctype.
    ls_itm-partship  = ls_f-partship.
    ls_itm-tranship  = ls_f-tranship.
    ls_itm-maktx     = ls_f-maktx.
    ls_itm-perin     = ls_f-perin.

    PERFORM conv_amt  USING ls_f-tolerance CHANGING ls_itm-tolerance lv_ok.
    PERFORM conv_date USING ls_f-aedat     CHANGING ls_itm-aedat     lv_ok.
    PERFORM conv_date USING ls_f-lastship  CHANGING ls_itm-lastship  lv_ok.

    DATA lv_d_lastnego TYPE d.
    CLEAR lv_d_lastnego.
    PERFORM conv_date USING ls_f-lastnego CHANGING lv_d_lastnego lv_ok.
    ls_itm-lastnego = lv_d_lastnego.

    PERFORM conv_date USING ls_f-perdt CHANGING ls_itm-perdt lv_ok.

    PERFORM conv_amt USING ls_f-poval CHANGING ls_itm-poval lv_ok.
    PERFORM conv_amt USING ls_f-lcamt CHANGING ls_itm-lcamt lv_ok.
    IF lv_ok IS INITIAL OR ls_itm-lcamt <= 0.
      PERFORM add_log USING 'LC ITEM' lv_row ls_f-lcintnum ls_f-ebeln c_err
                            'LC Amount is blank, zero or not a valid number'.
      CONTINUE.
    ENDIF.

    IF ls_itm-poval > 0 AND ls_itm-lcamt > ls_itm-poval.
      PERFORM add_log USING 'LC ITEM' lv_row ls_f-lcintnum ls_f-ebeln c_err
                            'LC Amount is greater than the PO value'.
      CONTINUE.
    ENDIF.

    IF p_test = 'X'.
      PERFORM add_log USING 'LC ITEM' lv_row ls_f-lcintnum ls_f-ebeln c_ok
                            'OK - ready to load'.
*     this block is new added - 12.12.2026 - next LCs of the file see this PO amount as used
      CLEAR ls_use.
      ls_use-ebeln  = ls_itm-ebeln.
      ls_use-amount = ls_itm-lcamt.
      COLLECT ls_use INTO gt_po_use.
*     end of new block
      CONTINUE.
    ENDIF.

    INSERT zicg_ta_lcap_trn FROM ls_itm.
    IF sy-subrc = 0.
      COMMIT WORK.
      PERFORM add_log USING 'LC ITEM' lv_row ls_f-lcintnum ls_f-ebeln c_ok
                            'PO item loaded'.
    ELSE.
      ROLLBACK WORK.
      PERFORM add_log USING 'LC ITEM' lv_row ls_f-lcintnum ls_f-ebeln c_err
                            'INSERT into ZICG_TA_LCAP_TRN failed'.
    ENDIF.

  ENDLOOP.

  SORT: gt_good_lc, gt_bad_lc.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  PROCESS_BOE_FLAT
*&      File 2 : BoE header + invoice items, all in one file. Header
*&      is read ONCE per (LC + Request No.), from the first row seen;
*&      every row is loaded as an invoice item.
*&---------------------------------------------------------------------*
FORM process_boe_flat.

  DATA: ls_f       TYPE ty_f_boe,
        ls_db      TYPE zlc_boe_req,
        ls_itm     TYPE zlc_boe_req_itm,
        ls_asg     TYPE zicg_ta_mmlcboe,
        ls_bsik    TYPE bsik,
        lv_row     TYPE i,
        lv_ok      TYPE c,
        lv_cur_ok  TYPE c,
        lv_cnt     TYPE i,
        lv_lcamt   TYPE zicg_ta_mmlcappl-lcrealamt,
        lv_used    TYPE zlc_boe_req-totamt,
        lv_u_tot   TYPE zlc_boe_req-totamt,          "this line is new added - 12.12.2026
        lv_u_acc   TYPE zlc_boe_req-boe_acc,         "this line is new added - 12.12.2026
        lv_seq     TYPE i,
        lv_txt     TYPE c LENGTH 200,
        lv_fi_cnt  TYPE i,
        lv_fi_miss TYPE c,
        lv_key     TYPE c LENGTH 30,
        lv_prev_ky TYPE c LENGTH 30.

  FIELD-SYMBOLS: <fs_bo> TYPE ty_f_boe.

  CHECK gt_f_boe IS NOT INITIAL.

* ---- resolve the LC key (internal or external) before grouping ----
  LOOP AT gt_f_boe ASSIGNING <fs_bo>.
    lv_seq = lv_seq + 1.
    <fs_bo>-seq = lv_seq.
    PERFORM alpha_in CHANGING <fs_bo>-lcintnum.
    PERFORM alpha_in CHANGING <fs_bo>-lifnr.
    PERFORM alpha_in CHANGING <fs_bo>-boe_doc.
    PERFORM alpha_in CHANGING <fs_bo>-ebeln.
    PERFORM alpha_in CHANGING <fs_bo>-inv_belnr.
    PERFORM resolve_lc_number USING    <fs_bo>-bukrs
                                       <fs_bo>-lcintnum
                                       <fs_bo>-lcdocno
                              CHANGING <fs_bo>-lcintnum.
  ENDLOOP.

  SORT gt_f_boe BY bukrs lcintnum reqno seq.

  LOOP AT gt_f_boe INTO ls_f.
    lv_row = ls_f-seq.

    CONCATENATE ls_f-bukrs ls_f-lcintnum ls_f-reqno INTO lv_key.

*   =====================================================================
*   HEADER - only on the first row of each (LC, Request No.) group.
*   Manual control break, not AT NEW: inside an AT NEW block ABAP fills
*   every component to the RIGHT of the control level with asterisks,
*   which would destroy the invoice-item columns we still need.
*   =====================================================================
    IF lv_key <> lv_prev_ky.
      lv_prev_ky = lv_key.
      CLEAR: ls_db, ls_asg, lv_txt.
      CLEAR lv_cur_ok.
      CLEAR lv_used.

      IF ls_f-lcintnum IS INITIAL.
        PERFORM add_log USING 'BOE HEADER' lv_row ls_f-lcdocno ls_f-reqno c_err
                              'LC could not be identified - give LCINTNUM or a valid LCDOCNO'.
      ENDIF.

*     -- precompute FI doc EXISTS-style check as a flag --
      CLEAR lv_fi_miss.
      IF p_chkfi = 'X' AND ls_f-boe_doc IS NOT INITIAL.
        CLEAR lv_fi_cnt.
        SELECT SINGLE COUNT(*) FROM bkpf INTO lv_fi_cnt
          WHERE bukrs = ls_f-bukrs AND belnr = ls_f-boe_doc
            AND gjahr = ls_f-gjahr.
        IF lv_fi_cnt = 0.
          lv_fi_miss = 'X'.
        ENDIF.
      ENDIF.

      CLEAR lv_lcamt.
      IF ls_f-lcintnum IS NOT INITIAL.
        SELECT SINGLE lcrealamt FROM zicg_ta_mmlcappl INTO lv_lcamt
          WHERE bukrs = ls_f-bukrs AND lcintnum = ls_f-lcintnum
            AND status = 'X'
            AND versb = ( SELECT MAX( versb ) FROM zicg_ta_mmlcappl
                           WHERE bukrs = ls_f-bukrs AND lcintnum = ls_f-lcintnum ).
        IF sy-subrc <> 0.
          READ TABLE gt_good_lc WITH KEY table_line = ls_f-lcintnum
               TRANSPORTING NO FIELDS BINARY SEARCH.
          IF sy-subrc <> 0.
            PERFORM add_log USING 'BOE HEADER' lv_row ls_f-lcintnum ls_f-reqno c_err
                                  'LC does not exist - BoE not loaded'.
          ENDIF.
        ENDIF.
      ENDIF.

      IF ls_f-lcintnum IS INITIAL.
*       already logged above, nothing further to do for this group

      ELSEIF ls_f-reqno IS INITIAL.
        PERFORM add_log USING 'BOE HEADER' lv_row ls_f-lcintnum space c_err
                              'BoE Request No. is blank'.

      ELSE.
        CLEAR lv_cnt.
        SELECT SINGLE COUNT(*) FROM zlc_boe_req INTO lv_cnt
          WHERE bukrs = ls_f-bukrs AND lcintnum = ls_f-lcintnum AND reqno = ls_f-reqno.
        IF lv_cnt > 0.
          PERFORM add_log USING 'BOE HEADER' lv_row ls_f-lcintnum ls_f-reqno c_warn
                                'BoE request already exists - row skipped'.

        ELSE.
          ls_db-bukrs    = ls_f-bukrs.
          ls_db-lcintnum = ls_f-lcintnum.
          ls_db-reqno    = ls_f-reqno.
          ls_db-gjahr    = ls_f-gjahr.
          ls_db-lifnr    = ls_f-lifnr.
          ls_db-werks    = ls_f-werks.
          ls_db-waers    = ls_f-waers.
          ls_db-boe_doc  = ls_f-boe_doc.
          ls_db-xblnr    = ls_f-lcintnum.
          ls_db-zuonr    = ls_f-lcintnum.
          ls_db-rel_seq  = c_fin_lvl.
          ls_db-status   = c_boe_posted.
          ls_db-ernam    = ls_f-ernam.
          ls_db-fin_name = ls_f-fin_name.
          IF ls_db-ernam IS INITIAL.
            ls_db-ernam = sy-uname.
          ENDIF.

          PERFORM conv_date USING ls_f-zfbdt    CHANGING ls_db-zfbdt    lv_ok.
          PERFORM conv_date USING ls_f-erdat    CHANGING ls_db-erdat    lv_ok.
          PERFORM conv_date USING ls_f-fin_date CHANGING ls_db-fin_date lv_ok.
          IF ls_db-erdat IS INITIAL.
            ls_db-erdat = sy-datum.
          ENDIF.

          PERFORM conv_amt USING ls_f-totamt CHANGING ls_db-totamt lv_ok.

          IF lv_ok IS INITIAL OR ls_db-totamt <= 0.
            PERFORM add_log USING 'BOE HEADER' lv_row ls_f-lcintnum ls_f-reqno c_err
                                  'BoE amount is blank, zero or not a valid number'.

          ELSE.
            IF lv_lcamt > 0.
*              SELECT SUM( totamt ) FROM zlc_boe_req INTO lv_used     "this block is changed - 12.12.2026
*                WHERE bukrs = ls_f-bukrs AND lcintnum = ls_f-lcintnum
*                  AND status <> '04'.
*             same as dialog CHECK_LC_BALANCE : accepted amount if filled, else total
              CLEAR lv_used.
              SELECT totamt boe_acc FROM zlc_boe_req INTO (lv_u_tot, lv_u_acc)
                WHERE bukrs = ls_f-bukrs AND lcintnum = ls_f-lcintnum
                  AND status <> '04'.
                IF lv_u_acc IS NOT INITIAL.
                  lv_used = lv_used + lv_u_acc.
                ELSE.
                  lv_used = lv_used + lv_u_tot.
                ENDIF.
              ENDSELECT.
            ENDIF.

            IF lv_lcamt > 0 AND ( lv_used + ls_db-totamt ) > lv_lcamt.
              PERFORM add_log USING 'BOE HEADER' lv_row ls_f-lcintnum ls_f-reqno c_err
                                    'BoE total would exceed the LC value - check the legacy amounts'.

            ELSEIF lv_fi_miss = 'X'.
              PERFORM add_log USING 'BOE HEADER' lv_row ls_f-lcintnum ls_f-reqno c_err
                                    'BoE FI document not found in BKPF for this Company Code / Year'.

            ELSEIF p_test = 'X'.
              PERFORM add_log USING 'BOE HEADER' lv_row ls_f-lcintnum ls_f-reqno c_ok
                                    'OK - ready to load'.
              lv_cur_ok = 'X'.

            ELSE.
              INSERT zlc_boe_req FROM ls_db.
              IF sy-subrc <> 0.
                ROLLBACK WORK.
                PERFORM add_log USING 'BOE HEADER' lv_row ls_f-lcintnum ls_f-reqno c_err
                                      'INSERT into ZLC_BOE_REQ failed'.
              ELSE.
                lv_cur_ok = 'X'.

                IF ls_f-boe_doc IS NOT INITIAL.
                  CLEAR ls_bsik.
                  SELECT SINGLE * FROM bsik INTO ls_bsik
                    WHERE bukrs = ls_f-bukrs AND lifnr = ls_f-lifnr
                      AND belnr = ls_f-boe_doc AND gjahr = ls_f-gjahr.

                  CLEAR ls_asg.
                  ls_asg-bukrs    = ls_f-bukrs.
                  ls_asg-lcintnum = ls_f-lcintnum.
                  ls_asg-lifnr    = ls_f-lifnr.
                  ls_asg-belnr    = ls_f-boe_doc.
                  ls_asg-gjahr    = ls_f-gjahr.
                  ls_asg-boedoc   = ls_f-boe_doc.
                  ls_asg-waers    = ls_f-waers.
                  ls_asg-wrbtr    = ls_db-totamt.
                  ls_asg-dmbtr    = ls_db-totamt.
                  ls_asg-budat    = ls_db-erdat.
                  ls_asg-zfbdt    = ls_db-zfbdt.
                  ls_asg-shkzg    = '-'.
                  IF ls_bsik-belnr IS NOT INITIAL.
                    ls_asg-buzei = ls_bsik-buzei.
                    ls_asg-blart = ls_bsik-blart.
                    ls_asg-shkzg = ls_bsik-shkzg.
                  ELSE.
                    ls_asg-blart = 'KZ'.
                  ENDIF.

                  INSERT zicg_ta_mmlcboe FROM ls_asg.
                  IF sy-subrc <> 0.
                    PERFORM add_log USING 'BOE HEADER' lv_row ls_f-lcintnum ls_f-reqno c_warn
                                          'BoE loaded, but the LC assignment row could not be created'.
                  ENDIF.
                ENDIF.

                COMMIT WORK.
                CONCATENATE 'BoE request loaded, FI doc' ls_f-boe_doc
                       INTO lv_txt SEPARATED BY space.
                PERFORM add_log USING 'BOE HEADER' lv_row ls_f-lcintnum ls_f-reqno c_ok lv_txt.
              ENDIF.
            ENDIF.
          ENDIF.
        ENDIF.
      ENDIF.
    ENDIF.

*   =====================================================================
*   INVOICE ITEM - runs for every row
*   =====================================================================
    IF lv_cur_ok IS INITIAL.
      PERFORM add_log USING 'BOE ITEM' lv_row ls_f-lcintnum ls_f-reqno c_warn
                            'BoE header failed or was skipped - item not loaded'.
      CONTINUE.
    ENDIF.

    CLEAR ls_itm.

    IF p_test IS INITIAL.
      CLEAR lv_cnt.
      SELECT SINGLE COUNT(*) FROM zlc_boe_req_itm INTO lv_cnt
        WHERE bukrs = ls_f-bukrs AND lcintnum = ls_f-lcintnum
          AND reqno = ls_f-reqno AND zeile = ls_f-zeile.
      IF lv_cnt > 0.
        PERFORM add_log USING 'BOE ITEM' lv_row ls_f-lcintnum ls_f-reqno c_warn
                              'BoE item already exists - row skipped'.
        CONTINUE.
      ENDIF.
    ENDIF.

    ls_itm-bukrs     = ls_f-bukrs.
    ls_itm-lcintnum  = ls_f-lcintnum.
    ls_itm-reqno     = ls_f-reqno.
    ls_itm-zeile     = ls_f-zeile.
    ls_itm-ebeln     = ls_f-ebeln.
    ls_itm-belnr     = ls_f-inv_belnr.
    ls_itm-gjahr     = ls_f-inv_gjahr.
    ls_itm-buzei     = ls_f-inv_buzei.
    ls_itm-waers     = ls_f-waers.
    ls_itm-po_remark = ls_f-po_remark.

    PERFORM conv_amt USING ls_f-wrbtr   CHANGING ls_itm-wrbtr   lv_ok.
    PERFORM conv_amt USING ls_f-boe_amt CHANGING ls_itm-boe_amt lv_ok.
    IF lv_ok IS INITIAL OR ls_itm-boe_amt <= 0.
      PERFORM add_log USING 'BOE ITEM' lv_row ls_f-lcintnum ls_f-reqno c_err
                            'BoE item amount is blank, zero or not a valid number'.
      CONTINUE.
    ENDIF.

    IF p_test = 'X'.
      PERFORM add_log USING 'BOE ITEM' lv_row ls_f-lcintnum ls_f-reqno c_ok
                            'OK - ready to load'.
      CONTINUE.
    ENDIF.

    INSERT zlc_boe_req_itm FROM ls_itm.
    IF sy-subrc = 0.
      COMMIT WORK.
      PERFORM add_log USING 'BOE ITEM' lv_row ls_f-lcintnum ls_f-reqno c_ok
                            'BoE item loaded'.
    ELSE.
      ROLLBACK WORK.
      PERFORM add_log USING 'BOE ITEM' lv_row ls_f-lcintnum ls_f-reqno c_err
                            'INSERT into ZLC_BOE_REQ_ITM failed'.
    ENDIF.

  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  PROCESS_FLC   -> ZICG_TA_FLCREQ (+ ZICG_TA_FLCPOST)
*&      File 3 : one row per acceptance.
*&---------------------------------------------------------------------*
FORM process_flc.

  DATA: ls_f    TYPE ty_f_flc,
        ls_db   TYPE zicg_ta_flcreq,
        ls_post TYPE zicg_ta_flcpost,
        lv_row  TYPE i,
        lv_ok   TYPE c,
        lv_cnt  TYPE i,
        lv_cat  TYPE zicg_ta_mmlcappl-lc_category,
        lv_txt  TYPE c LENGTH 200.

  CHECK gt_f_flc IS NOT INITIAL.

  LOOP AT gt_f_flc INTO ls_f.
    lv_row = sy-tabix.
    CLEAR: ls_db, ls_post, lv_txt.

    PERFORM alpha_in CHANGING ls_f-lcintnum.
    PERFORM alpha_in CHANGING ls_f-lifnr.
    PERFORM alpha_in CHANGING ls_f-ebeln.
    PERFORM alpha_in CHANGING ls_f-belnr_l.
    PERFORM alpha_in CHANGING ls_f-belnr_a.

    PERFORM resolve_lc_number USING    ls_f-bukrs
                                       ls_f-lcintnum
                                       ls_f-lcdocno
                              CHANGING ls_f-lcintnum.

    IF ls_f-lcintnum IS INITIAL.
      PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcdocno ls_f-reqno c_err
                            'LC could not be identified - give LCINTNUM or a valid LCDOCNO'.
      CONTINUE.
    ENDIF.

    CLEAR lv_cat.
    SELECT SINGLE lc_category FROM zicg_ta_mmlcappl INTO lv_cat
      WHERE bukrs = ls_f-bukrs AND lcintnum = ls_f-lcintnum
        AND status = 'X'
        AND versb = ( SELECT MAX( versb ) FROM zicg_ta_mmlcappl
                       WHERE bukrs = ls_f-bukrs AND lcintnum = ls_f-lcintnum ).
    IF sy-subrc <> 0.
      READ TABLE gt_good_lc WITH KEY table_line = ls_f-lcintnum
           TRANSPORTING NO FIELDS BINARY SEARCH.
      IF sy-subrc <> 0.
        PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_err
                              'LC does not exist - acceptance not loaded'.
        CONTINUE.
      ENDIF.
    ELSEIF lv_cat <> 'FRGN'.
      PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_err
                            'LC is not a Foreign (FRGN) LC'.
      CONTINUE.
    ENDIF.

    IF ls_f-reqno IS INITIAL.
      PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum space c_err
                            'FLC Request No. is blank'.
      CONTINUE.
    ENDIF.

    CLEAR lv_cnt.
    SELECT SINGLE COUNT(*) FROM zicg_ta_flcreq INTO lv_cnt WHERE reqno = ls_f-reqno.
    IF lv_cnt > 0.
      PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_warn
                            'FLC request already exists - row skipped'.
      CONTINUE.
    ENDIF.

    CLEAR lv_cnt.
    SELECT SINGLE COUNT(*) FROM zicg_ta_flcreq INTO lv_cnt
      WHERE bukrs = ls_f-bukrs AND lcintnum = ls_f-lcintnum AND status <> '04'.
    IF lv_cnt > 0.
      PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_err
                            'This LC already has an active acceptance request'.
      CONTINUE.
    ENDIF.

    CLEAR lv_cnt.
    SELECT SINGLE COUNT(*) FROM ekpo INTO lv_cnt
      WHERE ebeln = ls_f-ebeln AND ebelp = ls_f-ebelp.
    IF lv_cnt = 0.
      PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_err
                            'PO / PO item does not exist in EKPO'.
      CONTINUE.
    ENDIF.

    ls_db-bukrs    = ls_f-bukrs.
    ls_db-lcintnum = ls_f-lcintnum.
    ls_db-reqno    = ls_f-reqno.
    ls_db-ebeln    = ls_f-ebeln.
    ls_db-ebelp    = ls_f-ebelp.
    ls_db-lifnr    = ls_f-lifnr.
    ls_db-werks    = ls_f-werks.
    ls_db-prctr    = ls_f-prctr.
    ls_db-waers    = ls_f-waers.
    ls_db-status   = c_flc_posted.
    ls_db-ernam    = ls_f-ernam.
    ls_db-fin_name = ls_f-ernam.
    ls_db-erzet    = sy-uzeit.
    ls_db-fl_ship_conf  = 'X'.
    ls_db-fl_docs_bank  = 'X'.
    ls_db-fl_goods_port = 'X'.
    ls_db-fl_no_discrep = 'X'.
    IF ls_db-ernam IS INITIAL.
      ls_db-ernam = sy-uname.
    ENDIF.

    PERFORM conv_date USING ls_f-dpdat CHANGING ls_db-dpdat lv_ok.
    PERFORM conv_date USING ls_f-erdat CHANGING ls_db-erdat lv_ok.
    IF ls_db-erdat IS INITIAL.
      ls_db-erdat = sy-datum.
    ENDIF.
    ls_db-chk_date = ls_db-erdat.
    ls_db-fin_date = ls_db-erdat.

    PERFORM conv_amt USING ls_f-wkurs    CHANGING ls_db-wkurs    lv_ok.
    PERFORM conv_amt USING ls_f-dpamt_fc CHANGING ls_db-dpamt_fc lv_ok.
    IF lv_ok IS INITIAL OR ls_db-dpamt_fc <= 0.
      PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_err
                            'Down payment amount (FC) is blank, zero or invalid'.
      CONTINUE.
    ENDIF.
    PERFORM conv_amt USING ls_f-dpamt_lc CHANGING ls_db-dpamt_lc lv_ok.

    IF ls_db-wkurs <= 0.
      PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_err
                            'Exchange Rate is mandatory for a Foreign LC acceptance'.
      CONTINUE.
    ENDIF.

    IF ls_db-dpamt_lc IS INITIAL.
      ls_db-dpamt_lc = ls_db-dpamt_fc * ls_db-wkurs.
    ENDIF.

    IF p_chkfi = 'X'.
      IF ls_f-belnr_l IS NOT INITIAL.
        CLEAR lv_cnt.
        SELECT SINGLE COUNT(*) FROM bkpf INTO lv_cnt
          WHERE bukrs = ls_f-bukrs AND belnr = ls_f-belnr_l AND gjahr = ls_f-gjahr_l.
        IF lv_cnt = 0.
          PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_err
                                'Liability document (KR) not found in BKPF'.
          CONTINUE.
        ENDIF.
      ENDIF.
      IF ls_f-belnr_a IS NOT INITIAL.
        CLEAR lv_cnt.
        SELECT SINGLE COUNT(*) FROM bkpf INTO lv_cnt
          WHERE bukrs = ls_f-bukrs AND belnr = ls_f-belnr_a AND gjahr = ls_f-gjahr_a.
        IF lv_cnt = 0.
          PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_err
                                'Advance document (KZ) not found in BKPF'.
          CONTINUE.
        ENDIF.
      ENDIF.
    ENDIF.

    IF p_test = 'X'.
      PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_ok
                            'OK - ready to load'.
      CONTINUE.
    ENDIF.

    INSERT zicg_ta_flcreq FROM ls_db.
    IF sy-subrc <> 0.
      ROLLBACK WORK.
      PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_err
                            'INSERT into ZICG_TA_FLCREQ failed'.
      CONTINUE.
    ENDIF.

    IF ls_f-belnr_l IS NOT INITIAL OR ls_f-belnr_a IS NOT INITIAL.
      ls_post-bukrs          = ls_db-bukrs.
      ls_post-reqno          = ls_db-reqno.
      ls_post-lcintnum       = ls_db-lcintnum.
      ls_post-ebeln          = ls_db-ebeln.
      ls_post-lifnr          = ls_db-lifnr.
      ls_post-belnr_l        = ls_f-belnr_l.
      ls_post-gjahr_l        = ls_f-gjahr_l.
      ls_post-belnr_a        = ls_f-belnr_a.
      ls_post-gjahr_a        = ls_f-gjahr_a.
      ls_post-control_glacct = ls_f-gkont.
      ls_post-mwskz          = ls_f-mwskz.
      ls_post-wrbtr          = ls_db-dpamt_fc.
      ls_post-dmbtr          = ls_db-dpamt_lc.
      ls_post-waers          = ls_db-waers.
      ls_post-wkurs          = ls_db-wkurs.
      ls_post-prctr          = ls_db-prctr.
      ls_post-accept_date    = ls_db-erdat.
      ls_post-created_by     = sy-uname.

      INSERT zicg_ta_flcpost FROM ls_post.
      IF sy-subrc <> 0.
        PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_warn
                              'Request loaded, but the posting record could not be created'.
      ENDIF.
    ENDIF.

    COMMIT WORK.
    CONCATENATE 'Foreign LC acceptance loaded, docs' ls_f-belnr_l '/' ls_f-belnr_a
           INTO lv_txt SEPARATED BY space.
    PERFORM add_log USING 'FOREIGN LC' lv_row ls_f-lcintnum ls_f-reqno c_ok lv_txt.

  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  PROCESS_LONG_TEXT
*&      File 4 : 46A / 47A long texts, one row per text LINE.
*&      Lines belonging to the same (LC, TDID) are collected and saved
*&      as ONE SAPscript text through SAVE_TEXT - the same object/ID
*&      FORM EDIT_LC_LONG_TEXT reads on screen 0105. The first line is
*&      also written to ADDI_COND1 / ADDI_COND2 so the preview field on
*&      screen 100 is not empty, exactly like the dialog does.
*&---------------------------------------------------------------------*
FORM process_long_text.

  DATA: ls_f     TYPE ty_f_txt,
        ls_head  TYPE thead,
        lt_lines TYPE TABLE OF tline,
        ls_line  TYPE tline,
        lv_row   TYPE i,
        lv_seq   TYPE i,
        lv_cnt   TYPE i,
        lv_first TYPE c LENGTH 1000,
        lv_txt   TYPE c LENGTH 200,
        lv_lines TYPE i,
        lv_key   TYPE c LENGTH 20,
        lv_pv_ky TYPE c LENGTH 20,
        lv_pv_lc TYPE c LENGTH 10,
        lv_pv_id TYPE c LENGTH 4,
        lv_pv_rw TYPE i.

  FIELD-SYMBOLS: <fs_tx> TYPE ty_f_txt.

  CHECK gt_f_txt IS NOT INITIAL.

* ---- resolve LC key + keep the file order inside one text ----
  LOOP AT gt_f_txt ASSIGNING <fs_tx>.
    lv_seq = lv_seq + 1.
    <fs_tx>-seq = lv_seq.
    PERFORM alpha_in CHANGING <fs_tx>-lcintnum.
    TRANSLATE <fs_tx>-tdid TO UPPER CASE.
*   this block is new added - 12.12.2026 - 10 must come after 9, not after 1
    CONDENSE <fs_tx>-line_no NO-GAPS.
    IF <fs_tx>-line_no CO '0123456789'.
      UNPACK <fs_tx>-line_no TO <fs_tx>-line_no.
    ENDIF.
*   end of new block
    PERFORM resolve_lc_number USING    p_bukrs
                                       <fs_tx>-lcintnum
                                       <fs_tx>-lcdocno
                              CHANGING <fs_tx>-lcintnum.
  ENDLOOP.

  SORT gt_f_txt BY lcintnum tdid line_no seq.

  REFRESH lt_lines.
  CLEAR: lv_first, lv_pv_ky, lv_pv_lc, lv_pv_id, lv_pv_rw.

* Lines of one (LC, text ID) are collected, and the collected text is
* written out as soon as the key changes - and once more after the
* loop for the last group. A manual break is used rather than
* AT NEW / AT END OF because those blocks fill the columns to the
* right of the control level with asterisks, and because a CONTINUE
* inside the loop would skip an AT END OF block completely.
  LOOP AT gt_f_txt INTO ls_f.
    lv_row = ls_f-seq.

    CONCATENATE ls_f-lcintnum ls_f-tdid INTO lv_key.

*   ---- key changed : flush what was collected for the previous key ---
    IF lv_pv_ky IS NOT INITIAL AND lv_key <> lv_pv_ky.
      PERFORM save_one_long_text USING lv_pv_lc lv_pv_id lv_first lv_pv_rw
                                 CHANGING lt_lines.
      CLEAR lv_first.
    ENDIF.

    lv_pv_ky = lv_key.
    lv_pv_lc = ls_f-lcintnum.
    lv_pv_id = ls_f-tdid.
    lv_pv_rw = lv_row.

*   ---- row level checks ----
    IF ls_f-lcintnum IS INITIAL.
      PERFORM add_log USING 'LONG TEXT' lv_row ls_f-lcdocno ls_f-tdid c_err
                            'LC could not be identified - give LCINTNUM or a valid LCDOCNO'.
      CONTINUE.
    ENDIF.

    IF ls_f-tdid <> c_txt_46a AND ls_f-tdid <> c_txt_47a.
      PERFORM add_log USING 'LONG TEXT' lv_row ls_f-lcintnum ls_f-tdid c_err
                            'Text ID must be Z46A or Z47A'.
      CONTINUE.
    ENDIF.

    IF ls_f-text_line IS NOT INITIAL.
      CLEAR ls_line.
      ls_line-tdformat = '*'.
      ls_line-tdline   = ls_f-text_line.
      APPEND ls_line TO lt_lines.
      IF lv_first IS INITIAL.
        lv_first = ls_f-text_line.
      ENDIF.
    ENDIF.

  ENDLOOP.

* ---- last group ----
  IF lv_pv_ky IS NOT INITIAL.
    PERFORM save_one_long_text USING lv_pv_lc lv_pv_id lv_first lv_pv_rw
                               CHANGING lt_lines.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  SAVE_ONE_LONG_TEXT
*&      Writes the lines collected for one (LC, text ID) as a single
*&      SAPscript text - object ZLC, ID Z46A / Z47A, name = LC number -
*&      which is exactly what FORM EDIT_LC_LONG_TEXT reads back on
*&      screen 0105. The first line also goes into ADDI_COND1 /
*&      ADDI_COND2 so the preview field on screen 100 is not empty.
*&      The line table is always cleared before returning.
*&---------------------------------------------------------------------*
FORM save_one_long_text USING    pv_lcintnum TYPE any
                                 pv_tdid     TYPE any
                                 pv_first    TYPE any
                                 pv_row      TYPE i
                        CHANGING ct_lines    TYPE STANDARD TABLE.

  DATA: ls_head  TYPE thead,
        lv_lines TYPE i,
        lv_cnt   TYPE i,
        lv_txt   TYPE c LENGTH 200,
        lv_num   TYPE c LENGTH 10,
        lv_first TYPE c LENGTH 1000.

  CLEAR lv_lines.
  DESCRIBE TABLE ct_lines LINES lv_lines.

  IF lv_lines = 0.
    RETURN.
  ENDIF.

  IF pv_lcintnum IS INITIAL.
    REFRESH ct_lines.
    RETURN.
  ENDIF.

* ---- the LC must exist, either already in the table or loaded by File 1 ----
  CLEAR lv_cnt.
  SELECT SINGLE COUNT(*) FROM zicg_ta_mmlcappl INTO lv_cnt
    WHERE lcintnum = pv_lcintnum
      AND status   = 'X'.
  IF lv_cnt = 0.
    READ TABLE gt_good_lc WITH KEY table_line = pv_lcintnum
         TRANSPORTING NO FIELDS BINARY SEARCH.
    IF sy-subrc <> 0.
      PERFORM add_log USING 'LONG TEXT' pv_row pv_lcintnum pv_tdid c_err
                            'LC does not exist - long text not saved'.
      REFRESH ct_lines.
      RETURN.
    ENDIF.
  ENDIF.

  CLEAR lv_num.
  WRITE lv_lines TO lv_num LEFT-JUSTIFIED.
  CONDENSE lv_num.

  IF p_test = 'X'.
    CONCATENATE 'OK - ready to load,' lv_num 'line(s)'
           INTO lv_txt SEPARATED BY space.
    PERFORM add_log USING 'LONG TEXT' pv_row pv_lcintnum pv_tdid c_ok lv_txt.
    REFRESH ct_lines.
    RETURN.
  ENDIF.

  CLEAR ls_head.
  ls_head-tdobject   = c_txt_obj.
  ls_head-tdname     = pv_lcintnum.
  ls_head-tdid       = pv_tdid.
  ls_head-tdspras    = sy-langu.
  ls_head-tdlinesize = 132.
  ls_head-tdform     = 'SYSTEM'.

  CALL FUNCTION 'SAVE_TEXT'
    EXPORTING
      client          = sy-mandt
      header          = ls_head
      savemode_direct = 'X'
    TABLES
      lines           = ct_lines
    EXCEPTIONS
      id              = 1
      language        = 2
      name            = 3
      object          = 4
      OTHERS          = 5.

  IF sy-subrc <> 0.
    PERFORM add_log USING 'LONG TEXT' pv_row pv_lcintnum pv_tdid c_err
                          'SAVE_TEXT failed - long text not saved'.
    REFRESH ct_lines.
    RETURN.
  ENDIF.

  COMMIT WORK.

* ---- first line into the on-screen preview column ----
  lv_first = pv_first.
  IF pv_tdid = c_txt_46a.
    UPDATE zicg_ta_mmlcappl SET addi_cond1 = lv_first
      WHERE lcintnum = pv_lcintnum
        AND status   = 'X'.
  ELSE.
    UPDATE zicg_ta_mmlcappl SET addi_cond2 = lv_first
      WHERE lcintnum = pv_lcintnum
        AND status   = 'X'.
  ENDIF.
  IF sy-subrc = 0.
    COMMIT WORK.
  ENDIF.

  CONCATENATE 'Long text saved,' lv_num 'line(s)'
         INTO lv_txt SEPARATED BY space.
  PERFORM add_log USING 'LONG TEXT' pv_row pv_lcintnum pv_tdid c_ok lv_txt.

  REFRESH ct_lines.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  SCAN_ATTACHMENT_FOLDER          "this FORM is new added
*&      File 5, step 1 of 2.
*&      Reads the folder given in P_ATTDIR and turns every file name
*&      into an LC number + document type. NOTHING is guessed - a name
*&      that does not follow the convention is logged and skipped.
*&
*&          0010000141_PO.pdf   -> LC 0010000141, type PO
*&          0010000141_PI.pdf   -> LC 0010000141, type PI
*&          0010000141_PO2.pdf  -> LC 0010000141, type PO (2nd file)
*&
*&      The part after the 2-character type is deliberately ignored, so
*&      several files of the same type can live in one folder.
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
        lv_lcint  TYPE zicg_ta_mmlcappl-lcintnum,
        lv_seq    TYPE i,
        ls_att    TYPE ty_f_att,
        lv_msg    TYPE c LENGTH 200.

  CLEAR gt_f_att.
  CHECK p_attdir IS NOT INITIAL.

  lv_dir = p_attdir.

* ---- trailing backslash hata do, warna path mein '\\' ban jayega ----
  IF lv_dir CA '\'.
    lv_sep = '\'.
  ELSE.
    lv_sep = '/'.               "just in case a UNIX-style path is typed
  ENDIF.

  WHILE strlen( lv_dir ) > 0
    AND substring( val = lv_dir off = strlen( lv_dir ) - 1 len = 1 ) = lv_sep.
    lv_dir = substring( val = lv_dir off = 0 len = strlen( lv_dir ) - 1 ).
  ENDWHILE.

* ---- folder exist karta hai ya nahi ----
  DATA lv_exists TYPE abap_bool.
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

* ---- folder ki saari files list karo ----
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

    lv_seq = lv_seq + 1.
    lv_name = ls_file-filename.
    CONDENSE lv_name.
    CHECK lv_name IS NOT INITIAL.

    CLEAR: lv_stem, lv_ext, lv_lcpart, lv_tail, lv_type, lv_lcint, ls_att.

*   ---- extension alag karo : 0010000141_PO.pdf -> stem + ext ----
    IF lv_name CA '.'.
      SPLIT lv_name AT '.' INTO lv_stem lv_ext.
*     naam mein aur bhi dots ho sakte hain - aakhri dot tak ka hissa
*     stem hai, isliye baaki dots wapas jod do
      WHILE lv_ext CA '.'.
        DATA lv_more TYPE string.
        CLEAR lv_more.
        SPLIT lv_ext AT '.' INTO lv_more lv_ext.
        CONCATENATE lv_stem lv_more INTO lv_stem SEPARATED BY '.'.
      ENDWHILE.
    ELSE.
      lv_stem = lv_name.
    ENDIF.

*   ---- underscore par todo : LCnumber _ rest ----
    IF lv_stem NA '_'.
      CONCATENATE 'Name does not follow <LCNo>_<Type> -' lv_name
             INTO lv_msg SEPARATED BY space.
      PERFORM add_log USING 'ATTACHMENT' lv_seq space space c_warn lv_msg.
      CONTINUE.
    ENDIF.

    SPLIT lv_stem AT '_' INTO lv_lcpart lv_tail.
    CONDENSE: lv_lcpart, lv_tail.

    IF lv_lcpart IS INITIAL OR lv_tail IS INITIAL.
      CONCATENATE 'LC number or document type missing in the name -' lv_name
             INTO lv_msg SEPARATED BY space.
      PERFORM add_log USING 'ATTACHMENT' lv_seq space space c_warn lv_msg.
      CONTINUE.
    ENDIF.

*   ---- LC number sirf digits hone chahiye ----
    IF lv_lcpart CN '0123456789'.
      CONCATENATE 'LC number part is not numeric -' lv_name
             INTO lv_msg SEPARATED BY space.
      PERFORM add_log USING 'ATTACHMENT' lv_seq space space c_warn lv_msg.
      CONTINUE.
    ENDIF.

    lv_lcint = lv_lcpart.
    PERFORM alpha_in CHANGING lv_lcint.
    PERFORM map_lc_number CHANGING lv_lcint.        "this line is new added - 12.12.2026 legacy no. -> SAP no.

*   ---- doc type = pehle 2 characters, baaki ignore (PO1, PO2, POA...) ----
    TRANSLATE lv_tail TO UPPER CASE.
    IF strlen( lv_tail ) < 2.
      CONCATENATE 'Document type must be 2 characters -' lv_name
             INTO lv_msg SEPARATED BY space.
      PERFORM add_log USING 'ATTACHMENT' lv_seq lv_lcint space c_warn lv_msg.
      CONTINUE.
    ENDIF.
    lv_type = lv_tail(2).

*    IF lv_type <> c_doc_po AND lv_type <> c_doc_pi            "this block is changed - 12.12.2026
*   AND lv_type <> c_doc_bk AND lv_type <> c_doc_ot.
    IF lv_type <> c_doc_po AND lv_type <> c_doc_pi
   AND lv_type <> c_doc_bk AND lv_type <> c_doc_ex
   AND lv_type <> c_doc_ot AND lv_type <> c_doc_od
   AND lv_type <> c_doc_al AND lv_type <> c_doc_bc.
      CONCATENATE 'Unknown document type' lv_type '- use PO / PI / EX / OD / AL / BC :' lv_name
             INTO lv_msg SEPARATED BY space.
      PERFORM add_log USING 'ATTACHMENT' lv_seq lv_lcint lv_type c_warn lv_msg.
      CONTINUE.
    ENDIF.

    ls_att-lcintnum  = lv_lcint.
    ls_att-doc_type  = lv_type.
    ls_att-file_name = lv_name.
    CONCATENATE lv_dir lv_sep lv_name INTO ls_att-fullpath.
    ls_att-seq       = lv_seq.

    APPEND ls_att TO gt_f_att.

  ENDLOOP.

  SORT gt_f_att BY lcintnum doc_type file_name.

ENDFORM.                    " SCAN_ATTACHMENT_FOLDER

*&---------------------------------------------------------------------*
*&      Form  PROCESS_ATTACHMENTS             "this FORM is new added
*&      File 5, step 2 of 2.
*&      Every entry produced by SCAN_ATTACHMENT_FOLDER is validated
*&      against the LC, read as binary and written to
*&      ZICG_TA_LCATTACH - the same table FORM NEW_LC_ATTACHMENT in
*&      ZICG_PRG_APLC_008 writes, with the same RECORD_KEY pattern
*&      (LC number + 4-digit running number), so the file shows up
*&      normally under the ATTALL button on screen 100.
*&
*&      When P_ATTSUB is ticked the matching header checkbox is set
*&      too (PO_COPY for PO, PI_COPY for PI). This matters because
*&      FORM VALIDATE_LC_ATTACH_COUNT compares ticked boxes against
*&      attached files - a tick with no file, or a file with no tick,
*&      makes the LC fail validation later during Amendment/Closure.
*&---------------------------------------------------------------------*
FORM process_attachments.

  DATA: ls_f      TYPE ty_f_att,
        ls_attch  TYPE zicg_ta_lcattach,
        lt_bin    TYPE STANDARD TABLE OF solix,
        lv_len    TYPE i,
        lv_xstr   TYPE xstring,
        lv_cnt    TYPE i,
        lv_seq    TYPE i,
        lv_seq_c  TYPE n LENGTH 4,
        lv_row    TYPE i,
        lv_txt    TYPE c LENGTH 200,
        lv_path   TYPE string,
        lv_po_set TYPE c,
        lv_pi_set TYPE c,
        lv_done   TYPE c LENGTH 20,                  "this line is new added - 12.12.2026 ticks already set for this LC
        lv_max    TYPE zicg_ta_lcattach-record_key,  "this line is new added - 12.12.2026
        lv_key_l  TYPE i,                            "this line is new added - 12.12.2026
        lv_prev   TYPE zicg_ta_mmlcappl-lcintnum,
        lv_versb  TYPE zicg_ta_mmlcappl-versb.

  CHECK gt_f_att IS NOT INITIAL.

  LOOP AT gt_f_att INTO ls_f.
    lv_row = ls_f-seq.

*   ---- naya LC shuru hua : checkbox flags reset ----
    IF ls_f-lcintnum <> lv_prev.
      lv_prev = ls_f-lcintnum.
      CLEAR: lv_po_set, lv_pi_set, lv_done.
    ENDIF.

*   =================================================================
*   1. LC exist karta hai? (DB mein, ya isi run mein File 1 se bani)
*   =================================================================
    CLEAR: lv_cnt, lv_versb.
    SELECT SINGLE versb FROM zicg_ta_mmlcappl INTO lv_versb
      WHERE bukrs    = p_bukrs
        AND lcintnum = ls_f-lcintnum
        AND status   = 'X'.

    IF sy-subrc <> 0.
      READ TABLE gt_good_lc WITH KEY table_line = ls_f-lcintnum
           TRANSPORTING NO FIELDS BINARY SEARCH.
      IF sy-subrc <> 0.
        CONCATENATE 'LC does not exist -' ls_f-file_name 'not loaded'
               INTO lv_txt SEPARATED BY space.
        PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-lcintnum ls_f-doc_type
                              c_err lv_txt.
        CONTINUE.
      ENDIF.
*     test run mein LC abhi DB mein nahi hai, legacy LC hamesha 00
      lv_versb = '00'.
    ENDIF.

*   =================================================================
*   2. wahi file pehle se load to nahi hai (re-run safety)
*   =================================================================
    IF p_test IS INITIAL.
CLEAR lv_cnt.
DATA(lv_key_pattern) = ls_f-lcintnum && '%'.

SELECT SINGLE COUNT(*) FROM zicg_ta_lcattach INTO lv_cnt
  WHERE record_key LIKE lv_key_pattern
    AND file_name  = ls_f-file_name
    AND del        = space.
      IF lv_cnt > 0.
        CONCATENATE 'Already attached to this LC -' ls_f-file_name 'skipped'
               INTO lv_txt SEPARATED BY space.
        PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-lcintnum ls_f-doc_type
                              c_warn lv_txt.
        CONTINUE.
      ENDIF.
    ENDIF.

*   =================================================================
*   3. file ko binary padho - test run mein bhi, taaki cutover se
*      pehle pata chal jaye ki koi file corrupt/locked to nahi
*   =================================================================
    CLEAR: lt_bin, lv_len, lv_xstr.
    lv_path = ls_f-fullpath.

    CALL METHOD cl_gui_frontend_services=>gui_upload
      EXPORTING
        filename                = lv_path
        filetype                = 'BIN'
      IMPORTING
        filelength              = lv_len
      CHANGING
        data_tab                = lt_bin
      EXCEPTIONS
        file_open_error         = 1
        file_read_error         = 2
        no_authority            = 6
        access_denied           = 13
        OTHERS                  = 19.

    IF sy-subrc <> 0.
      CONCATENATE 'File could not be read -' ls_f-file_name
             INTO lv_txt SEPARATED BY space.
      PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-lcintnum ls_f-doc_type
                            c_err lv_txt.
      CONTINUE.
    ENDIF.

    IF lv_len = 0.
      CONCATENATE 'File is empty (0 bytes) -' ls_f-file_name
             INTO lv_txt SEPARATED BY space.
      PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-lcintnum ls_f-doc_type
                            c_err lv_txt.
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
      CONCATENATE 'Binary conversion failed -' ls_f-file_name
             INTO lv_txt SEPARATED BY space.
      PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-lcintnum ls_f-doc_type
                            c_err lv_txt.
      CONTINUE.
    ENDIF.

*   =================================================================
*   4. TEST RUN : yahin ruk jao, kuch bhi likhna nahi hai
*   =================================================================
    IF p_test = 'X'.
      CONCATENATE 'OK - ready to load (' ls_f-doc_type ')' ls_f-file_name
             INTO lv_txt SEPARATED BY space.
      PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-lcintnum ls_f-doc_type
                            c_ok lv_txt.
      CONTINUE.
    ENDIF.

*   =================================================================
*   5. RECORD_KEY : LC number + 4-digit running number, bilkul
*      NEW_LC_ATTACHMENT jaisa, taaki ek LC ki kai files ka key
*      alag-alag rahe aur ek doosre ko overwrite na karein
*   =================================================================
    CLEAR lv_seq.
DATA(lv_seq_key_pattern) = ls_f-lcintnum && '%'.

*SELECT SINGLE COUNT(*) FROM zicg_ta_lcattach INTO lv_seq        "this block is changed - 12.12.2026
*  WHERE record_key LIKE lv_seq_key_pattern.
*   highest running no. + 1 (COUNT + 1 gives a duplicate key when a file in between was deleted)
    CLEAR lv_max.
    SELECT MAX( record_key ) FROM zicg_ta_lcattach INTO lv_max
      WHERE record_key LIKE lv_seq_key_pattern.
    lv_key_l = strlen( ls_f-lcintnum ).
    IF lv_max IS NOT INITIAL AND strlen( lv_max ) >= lv_key_l + 4
       AND lv_max+lv_key_l(4) CO '0123456789'.
      lv_seq = lv_max+lv_key_l(4).
    ENDIF.
    lv_seq   = lv_seq + 1.
    lv_seq_c = lv_seq.

    CLEAR ls_attch.
    ls_attch-record_key   = ls_f-lcintnum && lv_seq_c.
    ls_attch-versb        = lv_versb.
    ls_attch-file_name    = ls_f-file_name.
*    ls_attch-doc_type     = ls_f-doc_type.                    "this block is changed - 12.12.2026
*   dialog knows only EX (bank issued LC copy, shown in Accept / bank letter), others blank
    IF ls_f-doc_type = c_doc_bk OR ls_f-doc_type = c_doc_ex.
      ls_attch-doc_type = c_doc_ex.
    ELSE.
      CLEAR ls_attch-doc_type.
    ENDIF.
    TRANSLATE ls_attch-file_name TO UPPER CASE.                 "dialog stores names in upper case
    ls_attch-file_content = lv_xstr.
    CLEAR ls_attch-del.

    INSERT zicg_ta_lcattach FROM ls_attch.
    IF sy-subrc <> 0.
      ROLLBACK WORK.
      CONCATENATE 'INSERT into ZICG_TA_LCATTACH failed -' ls_f-file_name
             INTO lv_txt SEPARATED BY space.
      PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-lcintnum ls_f-doc_type
                            c_err lv_txt.
      CONTINUE.
    ENDIF.

    COMMIT WORK.

    CONCATENATE 'Attachment loaded (' ls_f-doc_type ')' ls_f-file_name
           INTO lv_txt SEPARATED BY space.
    PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-lcintnum ls_f-doc_type
                          c_ok lv_txt.

*   =================================================================
*   6. header checkbox sync - ek LC ke liye ek hi baar
*   =================================================================
    CHECK p_attsub = 'X'.

*   this block is changed - 12.12.2026 - all 6 header ticks, so VALIDATE_LC_ATTACH_COUNT
*   finds a tick for every file (old code ticked only PO / PI)
    CHECK lv_done NS ls_f-doc_type.
    CASE ls_f-doc_type.
      WHEN c_doc_po.
        UPDATE zicg_ta_mmlcappl SET po_copy = 'X'
          WHERE bukrs = p_bukrs AND lcintnum = ls_f-lcintnum AND status = 'X'.
      WHEN c_doc_pi.
        UPDATE zicg_ta_mmlcappl SET pi_copy = 'X'
          WHERE bukrs = p_bukrs AND lcintnum = ls_f-lcintnum AND status = 'X'.
      WHEN c_doc_bk OR c_doc_ex.
        UPDATE zicg_ta_mmlcappl SET zzextlccopy = 'X'
          WHERE bukrs = p_bukrs AND lcintnum = ls_f-lcintnum AND status = 'X'.
      WHEN c_doc_ot OR c_doc_od.
        UPDATE zicg_ta_mmlcappl SET zzothdoc = 'X'
          WHERE bukrs = p_bukrs AND lcintnum = ls_f-lcintnum AND status = 'X'.
      WHEN c_doc_al.
        UPDATE zicg_ta_mmlcappl SET zzamendltr = 'X'
          WHERE bukrs = p_bukrs AND lcintnum = ls_f-lcintnum AND status = 'X'.
      WHEN c_doc_bc.
        UPDATE zicg_ta_mmlcappl SET zzbankclose = 'X'
          WHERE bukrs = p_bukrs AND lcintnum = ls_f-lcintnum AND status = 'X'.
    ENDCASE.
    IF sy-subrc = 0.
      COMMIT WORK.
      CONCATENATE lv_done ls_f-doc_type INTO lv_done.
      CONCATENATE 'Checkbox for' ls_f-doc_type 'ticked on the LC header'
             INTO lv_txt SEPARATED BY space.
      PERFORM add_log USING 'ATTACHMENT' lv_row ls_f-lcintnum ls_f-doc_type c_ok lv_txt.
    ENDIF.
*   end of changed block

  ENDLOOP.

ENDFORM.                    " PROCESS_ATTACHMENTS

*&---------------------------------------------------------------------*
*&      Form  SHOW_LOG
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
    MESSAGE 'No data was found in the selected files.' TYPE 'S' DISPLAY LIKE 'W'.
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

  add_c 'OBJECT' 'Object'        14.
  add_c 'ROW'    'File Row'       8.
  add_c 'KEY1'   'LC Number'     14.
  add_c 'KEY2'   'Item / Req.No' 14.
  add_c 'MSGTY'  'Type'           4.
  add_c 'TEXT'   'Message'       90.

  CLEAR ls_layout.
  ls_layout-zebra             = 'X'.
  ls_layout-colwidth_optimize = 'X'.
  ls_layout-lights_fieldname  = 'LIGHT'.
  ls_layout-lights_tabname    = 'GT_LOG'.

  WRITE: gv_cnt_ok TO lv_ok LEFT-JUSTIFIED,
         gv_cnt_wa TO lv_wa LEFT-JUSTIFIED,
         gv_cnt_er TO lv_er LEFT-JUSTIFIED.

  IF p_test = 'X'.
    CONCATENATE 'TEST RUN (nothing saved) - OK:' lv_ok '| Skipped:' lv_wa '| Errors:' lv_er
           INTO lv_title SEPARATED BY space.
  ELSE.
    CONCATENATE 'UPDATE RUN - Loaded:' lv_ok '| Skipped:' lv_wa '| Errors:' lv_er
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
*&      Form  DOWNLOAD_LOG
*&---------------------------------------------------------------------*
FORM download_log.

  DATA: lt_out TYPE TABLE OF string,
        lv_ln  TYPE string,
        ls_l   TYPE ty_log,
        lv_row TYPE c LENGTH 10,
        lv_str TYPE string.

  lv_ln = 'Object' && c_tab && 'Row' && c_tab && 'LC Number' && c_tab &&
          'Item/ReqNo' && c_tab && 'Type' && c_tab && 'Message'.
  APPEND lv_ln TO lt_out.

  LOOP AT gt_log INTO ls_l.
    WRITE ls_l-row TO lv_row LEFT-JUSTIFIED.
    lv_ln = ls_l-object && c_tab && lv_row && c_tab && ls_l-key1 && c_tab &&
            ls_l-key2 && c_tab && ls_l-msgty && c_tab && ls_l-text.
    APPEND lv_ln TO lt_out.
  ENDLOOP.

  lv_str = p_logfl.

  CALL METHOD cl_gui_frontend_services=>gui_download
    EXPORTING
      filename = lv_str
      filetype = 'ASC'
    CHANGING
      data_tab = lt_out
    EXCEPTIONS
      OTHERS   = 1.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  DOWNLOAD_TEMPLATES
*&      Writes the template files to the desktop. Each data file has
*&      TWO header rows - row 1 the technical field name, row 2 the
*&      business description - followed by filled example rows.
*&      READ_FILE skips both header rows, so the template can be filled
*&      and saved straight back to tab-delimited text.
*&      A fifth file is written for attachments: it is NOT an upload
*&      file, only the naming instructions to hand to the client.
*&---------------------------------------------------------------------*
FORM download_templates.

  DATA: lv_dir  TYPE string,
        lv_path TYPE string,
        lt_out  TYPE TABLE OF string,
        lv_ln   TYPE string.

  CALL METHOD cl_gui_frontend_services=>get_desktop_directory
    CHANGING
      desktop_directory = lv_dir
    EXCEPTIONS
      OTHERS            = 1.

  IF lv_dir IS INITIAL.
    lv_dir = 'C:\temp'.
  ENDIF.

  DEFINE write_template.
    CONCATENATE lv_dir '\' &1 INTO lv_path.
    CALL METHOD cl_gui_frontend_services=>gui_download
      EXPORTING
        filename = lv_path
        filetype = 'ASC'
      CHANGING
        data_tab = lt_out
      EXCEPTIONS
        OTHERS   = 1.
  END-OF-DEFINITION.

* ================= File 1 : LC =================
  REFRESH lt_out.
  lv_ln = 'LC_CATEGORY' && c_tab && 'LCINTNUM' && c_tab && 'LC_STATUS' && c_tab && 'LCDOCNO'
          && c_tab && 'LCDOCDT' && c_tab && 'LCINTDT' && c_tab && 'GJAHR' && c_tab && 'EBELN'
          && c_tab && 'ZEILE' && c_tab && 'LCAMT' && c_tab && 'VERTICAL' && c_tab && 'HBKID'
          && c_tab && 'HKTID' && c_tab && 'LCTYPE' && c_tab && 'NATURE_OF_LC' && c_tab && 'BUKRS'
          && c_tab && 'LIFNR' && c_tab && 'WAERS' && c_tab && 'WKURS' && c_tab && 'AEDAT'
          && c_tab && 'POVAL' && c_tab && 'ITEM_WAERS' && c_tab && 'ZTERM' && c_tab && 'INCO1'
          && c_tab && 'MAKTX' && c_tab && 'LASTSHIP' && c_tab && 'LASTNEGO' && c_tab && 'EXPDATE'
          && c_tab && 'PLACE_OF_EXPIRY' && c_tab && 'PERIN' && c_tab && 'PERDT'
          && c_tab && 'APPLICANT' && c_tab && 'CONSIGNEE' && c_tab && 'BENEFICIARY'
          && c_tab && 'BENEFICIARY_CONTACT' && c_tab && 'ERNAM' && c_tab && 'AMT_OF_MATERIAL'
          && c_tab && 'CGST' && c_tab && 'SGST' && c_tab && 'IGST' && c_tab && 'ADD_GST'
          && c_tab && 'SUB_TOTAL' && c_tab && 'LESS_TDS' && c_tab && 'AMT_ADV_MINUS'
          && c_tab && 'BALANCE_AMT' && c_tab && 'ADD_INTEREST' && c_tab && 'INTEREST_DAY'
          && c_tab && 'ADDED_INTEREST_AMT' && c_tab && 'ADD_GST_INTEREST' && c_tab && 'DEBIT_NOTE'
          && c_tab && 'LESS_TDS_10' && c_tab && 'TOTAL_INTEREST' && c_tab && 'AMT_OF_LC'
          && c_tab && 'TOLERANCE' && c_tab && 'LCBNKAMT' && c_tab && 'LCREALAMT'
          && c_tab && 'UTILAMNT' && c_tab && 'AMT_IN_WORD' && c_tab && 'VAR_IN_LC_AMT'
          && c_tab && 'CREDIT_AVL_BY' && c_tab && 'CREDIT_MODE' && c_tab && 'USANCE_DRAFTS'
          && c_tab && 'DRAFTS_DRAWN' && c_tab && 'DEFERRED_PAYMENT' && c_tab && 'PARTSHIP'
          && c_tab && 'TRANSHIP' && c_tab && 'SHIMPENT_FROM' && c_tab && 'SHIMPENT_TO'
          && c_tab && 'DESC_OF_GOODS' && c_tab && 'ADDI_COND1' && c_tab && 'ADDI_COND2'
          && c_tab && 'CHARGES' && c_tab && 'DOC_PRESENT' && c_tab && 'CONFIRM_INST'
          && c_tab && 'CREDIT_TO_ADVISED' && c_tab && 'INSTRUC_FOR_BNK' && c_tab && 'BANK_NAME'
          && c_tab && 'BRANCH' && c_tab && 'ACCOUNT_NO' && c_tab && 'IFSC_CODE'
          && c_tab && 'SWIFT_CODE' && c_tab && 'CONTACT_PERSON' && c_tab && 'CONTACT_NUMBER'
          && c_tab && 'EMAIL_ID'
          && c_tab && 'ZZUSNC_DAYS' && c_tab && 'ACCTYP' && c_tab && 'LCCLOSE'      "this line is new added - 12.12.2026
          && c_tab && 'LCREASON' && c_tab && 'LCOTHRSN'.                            "this line is new added - 12.12.2026
  APPEND lv_ln TO lt_out.
  lv_ln = 'LC Category (DOM/FRGN)' && c_tab && 'Internal LC No. (legacy)'
          && c_tab && 'LC Status (99=Live 97=Closed)' && c_tab && 'External / Bank LC No.'
          && c_tab && 'External LC Date' && c_tab && 'LC Date'
          && c_tab && 'Fiscal Year (blank=derived)' && c_tab && 'PO Number  << REQUIRED'
          && c_tab && 'PO Line No.' && c_tab && 'LC Amount for this PO'
          && c_tab && 'Vertical  << REQUIRED' && c_tab && 'House Bank  << REQUIRED'
          && c_tab && 'Bank Account ID' && c_tab && 'Type of LC (U=Usance S=Sight)'
          && c_tab && 'Nature of LC (blank=IREV)' && c_tab && 'Company Code (blank=from PO)'
          && c_tab && 'Vendor (blank=from PO)' && c_tab && 'LC Currency (blank=from PO)'
          && c_tab && 'Exchange Rate (blank=from PO)' && c_tab && 'PO Date (blank=from PO)'
          && c_tab && 'PO Value (blank=from PO)' && c_tab && 'PO Currency (blank=from PO)'
          && c_tab && 'Payment Terms (blank=from PO)' && c_tab && 'Incoterms (blank=from PO)'
          && c_tab && 'Material Desc. (blank=from PO)' && c_tab && '44C Latest Shipment Date'
          && c_tab && 'Last Negotiation (blank=+21d)' && c_tab && '31D Date of Expiry (blank=+21d)'
          && c_tab && '31D Place of Expiry' && c_tab && 'Proforma Invoice No.'
          && c_tab && 'Proforma Invoice Date' && c_tab && '50 Applicant (blank=comp.code)'
          && c_tab && 'Consignee (blank=PO plant)' && c_tab && '59 Beneficiary (blank=vendor)'
          && c_tab && 'Beneficiary Contact' && c_tab && 'Created By (legacy user)'
          && c_tab && 'Amount of Material' && c_tab && 'CGST %' && c_tab && 'SGST %'
          && c_tab && 'IGST %' && c_tab && 'Add: GST Amount' && c_tab && 'Sub Total'
          && c_tab && 'Less: TDS (194Q)' && c_tab && 'Less: Amount Advanced'
          && c_tab && 'Balance Amount' && c_tab && 'Interest Rate % p.a.'
          && c_tab && 'Interest Days' && c_tab && 'Interest Amount' && c_tab && 'GST on Interest'
          && c_tab && 'Debit Note' && c_tab && 'Less: TDS 10% on Interest'
          && c_tab && 'Total Interest' && c_tab && 'Amount of LC' && c_tab && 'Tolerance %'
          && c_tab && 'LC Bank Value' && c_tab && 'Final LC Amount  << REQUIRED'
          && c_tab && 'LC Amount in INR (blank=calc)' && c_tab && 'Amount in Words'
          && c_tab && '39A Variation (blank=NA)' && c_tab && '41D Credit Available With/By'
          && c_tab && 'Credit Mode' && c_tab && '42C Usance of the Drafts'
          && c_tab && '42A Drafts To be Drawn On' && c_tab && '42P Deferred Payment, If Any'
          && c_tab && '43P Partial Shipment (A/NA)' && c_tab && '43T Transhipment (A/NA)'
          && c_tab && '44A Shipment From' && c_tab && '44B Shipment To (blank=PO plant)'
          && c_tab && '45A Description of Goods' && c_tab && '46A preview (full text = File 4)'
          && c_tab && '47A preview (full text = File 4)' && c_tab && '71B Charges'
          && c_tab && '48 Documents to be Presented' && c_tab && '49 Confirmation Instructions'
          && c_tab && '57A/D Credit to be Advised To' && c_tab && '78 Paying/Negotiating Bank'
          && c_tab && 'Vendor Bank Name' && c_tab && 'Vendor Bank Branch'
          && c_tab && 'Vendor Account No.' && c_tab && 'IFSC Code' && c_tab && 'SWIFT Code'
          && c_tab && 'Contact Person' && c_tab && 'Contact Number' && c_tab && 'Email ID'
          && c_tab && 'Usance Period (days)' && c_tab && 'CC Account No.'                    "this line is new added - 12.12.2026
          && c_tab && 'LC Close Date (only 97)' && c_tab && 'Close Reason N/E/C/B/O (only 97)'
          && c_tab && 'Other Close Reason (if O)'.
  APPEND lv_ln TO lt_out.

* example: LC 0010000141 has TWO POs. Row 1 carries the full header,
* terms & conditions and vendor bank. Row 2 repeats only the LC number
* and the second PO - every other header column stays blank there.
  lv_ln = 'DOM' && c_tab && '0010000141' && c_tab && '99' && c_tab && 'BC0012345'
          && c_tab && '05.04.2026' && c_tab && '01.04.2026' && c_tab && '2026'
          && c_tab && '4000196843' && c_tab && '1' && c_tab && '1795644.00' && c_tab && 'INFRA'
          && c_tab && 'ICIC1' && c_tab && 'CA01' && c_tab && 'U' && c_tab && 'IREV' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '25.06.2026' && c_tab && ''
          && c_tab && '16.07.2026' && c_tab && 'INDIA' && c_tab && 'SMSL/EMIPL/MAR2026/03'
          && c_tab && '07.04.2026' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && 'contact@vendor.com' && c_tab && 'USER01' && c_tab && '1795644.00'
          && c_tab && '9.00' && c_tab && '9.00' && c_tab && '0.00' && c_tab && '323216.00'
          && c_tab && '2118860.00' && c_tab && '1796.00' && c_tab && '0.00' && c_tab && '2117064.00'
          && c_tab && '6.97' && c_tab && '90' && c_tab && '36384.00' && c_tab && '6549.00'
          && c_tab && '42933.00' && c_tab && '3638.00' && c_tab && '39295.00'
          && c_tab && '2156359.00' && c_tab && '0.00' && c_tab && '2156359.00'
          && c_tab && '2156359.00' && c_tab && ''
          && c_tab && 'INR Twenty One Lakh Fifty Six Thousand Three Hundred Fifty Nine Only'
          && c_tab && 'NA' && c_tab && 'ICICI Bank' && c_tab && ''
          && c_tab && '90 days from the date of Invoice.' && c_tab && 'Our Bank Details'
          && c_tab && 'NA' && c_tab && 'A' && c_tab && 'A' && c_tab && 'Anywhere From India'
          && c_tab && ''
          && c_tab && 'Supply of spares as per PO No. 4000196843 Date 30.03.2026'
          && c_tab && '' && c_tab && ''
          && c_tab && 'Applicant bank charges to applicant, beneficiary bank charges to beneficiary.'
          && c_tab && 'Documents must be presented within 21 days from date of shipment.'
          && c_tab && 'Not Required'
          && c_tab && 'ICICI Bank, Bund Garden Branch, Pune, SWIFT ICICINBBCTS' && c_tab && ''
          && c_tab && 'ICICI Bank' && c_tab && 'Pune' && c_tab && '000000000000'
          && c_tab && 'ICIC0000000' && c_tab && 'ICICINBBXXX' && c_tab && 'Vendor Contact'
          && c_tab && '9999999999' && c_tab && 'contact@vendor.com'
          && c_tab && '90' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''.   "this line is new added - 12.12.2026
  APPEND lv_ln TO lt_out.
  lv_ln = '' && c_tab && '0010000141' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '4000196844' && c_tab && '2' && c_tab && '500000.00'
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && ''
          && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && '' && c_tab && ''.     "this line is new added - 12.12.2026
  APPEND lv_ln TO lt_out.

  write_template 'ZLC_TMPL_1_LC.txt'.

* ================= File 2 : BoE =================
  REFRESH lt_out.
  lv_ln = 'BUKRS' && c_tab && 'LCINTNUM' && c_tab && 'LCDOCNO' && c_tab && 'REQNO'
          && c_tab && 'GJAHR' && c_tab && 'LIFNR' && c_tab && 'WERKS' && c_tab && 'TOTAMT'
          && c_tab && 'WAERS' && c_tab && 'ZFBDT' && c_tab && 'BOE_DOC' && c_tab && 'ERNAM'
          && c_tab && 'ERDAT' && c_tab && 'FIN_NAME' && c_tab && 'FIN_DATE' && c_tab && 'ZEILE'
          && c_tab && 'EBELN' && c_tab && 'INV_BELNR' && c_tab && 'INV_GJAHR'
          && c_tab && 'INV_BUZEI' && c_tab && 'WRBTR' && c_tab && 'BOE_AMT' && c_tab && 'PO_REMARK'.
  APPEND lv_ln TO lt_out.
  lv_ln = 'Company Code' && c_tab && 'Internal LC No. (or use LCDOCNO)'
          && c_tab && 'External LC No. (if no LCINTNUM)' && c_tab && 'BoE Request No.'
          && c_tab && 'BoE Fiscal Year' && c_tab && 'Vendor' && c_tab && 'Plant'
          && c_tab && 'Total BoE Amount' && c_tab && 'Currency' && c_tab && 'Due Date'
          && c_tab && 'Posted FI Document (KZ)' && c_tab && 'Created By' && c_tab && 'Created On'
          && c_tab && 'Finance User' && c_tab && 'Finance Date' && c_tab && 'Item Line No.'
          && c_tab && 'PO Number' && c_tab && 'Vendor Invoice Document' && c_tab && 'Invoice Year'
          && c_tab && 'Invoice Item' && c_tab && 'Invoice Open Amount'
          && c_tab && 'Amount Claimed on BoE' && c_tab && 'Remark'.
  APPEND lv_ln TO lt_out.

  lv_ln = '1000' && c_tab && '0010000141' && c_tab && '' && c_tab && '1' && c_tab && '2026'
          && c_tab && '10021508' && c_tab && '1100' && c_tab && '900000.00' && c_tab && 'INR'
          && c_tab && '10.09.2026' && c_tab && '1900004567' && c_tab && 'USER01'
          && c_tab && '01.06.2026' && c_tab && 'USER02' && c_tab && '05.06.2026' && c_tab && '1'
          && c_tab && '4000196843' && c_tab && '5100001234' && c_tab && '2026' && c_tab && '001'
          && c_tab && '500000.00' && c_tab && '500000.00' && c_tab && 'First partial claim'.
  APPEND lv_ln TO lt_out.
  lv_ln = '1000' && c_tab && '0010000141' && c_tab && '' && c_tab && '1' && c_tab && '2026'
          && c_tab && '10021508' && c_tab && '1100' && c_tab && '900000.00' && c_tab && 'INR'
          && c_tab && '10.09.2026' && c_tab && '1900004567' && c_tab && 'USER01'
          && c_tab && '01.06.2026' && c_tab && 'USER02' && c_tab && '05.06.2026' && c_tab && '2'
          && c_tab && '4000196843' && c_tab && '5100001235' && c_tab && '2026' && c_tab && '001'
          && c_tab && '400000.00' && c_tab && '400000.00' && c_tab && ''.
  APPEND lv_ln TO lt_out.

  write_template 'ZLC_TMPL_2_BOE.txt'.

* ================= File 3 : Foreign LC =================
  REFRESH lt_out.
  lv_ln = 'BUKRS' && c_tab && 'LCINTNUM' && c_tab && 'LCDOCNO' && c_tab && 'REQNO'
          && c_tab && 'EBELN' && c_tab && 'EBELP' && c_tab && 'LIFNR' && c_tab && 'WERKS'
          && c_tab && 'PRCTR' && c_tab && 'WAERS' && c_tab && 'DPAMT_FC' && c_tab && 'WKURS'
          && c_tab && 'DPAMT_LC' && c_tab && 'DPDAT' && c_tab && 'BELNR_L' && c_tab && 'GJAHR_L'
          && c_tab && 'BELNR_A' && c_tab && 'GJAHR_A' && c_tab && 'GKONT' && c_tab && 'MWSKZ'
          && c_tab && 'ERNAM' && c_tab && 'ERDAT'.
  APPEND lv_ln TO lt_out.
  lv_ln = 'Company Code' && c_tab && 'Internal LC No. (or use LCDOCNO)'
          && c_tab && 'External LC No. (if no LCINTNUM)' && c_tab && 'FLC Request No.'
          && c_tab && 'PO Number' && c_tab && 'PO Item' && c_tab && 'Vendor' && c_tab && 'Plant'
          && c_tab && 'Profit Center' && c_tab && 'Currency'
          && c_tab && 'Down Payment (Foreign Curr.)' && c_tab && 'Exchange Rate'
          && c_tab && 'Down Payment (INR)' && c_tab && 'Down Payment Date'
          && c_tab && 'Liability Document (KR)' && c_tab && 'Liability Doc Year'
          && c_tab && 'Advance Document (KZ)' && c_tab && 'Advance Doc Year'
          && c_tab && 'Control G/L Account' && c_tab && 'Tax Code' && c_tab && 'Created By'
          && c_tab && 'Created On'.
  APPEND lv_ln TO lt_out.

  lv_ln = '1000' && c_tab && '0010000456' && c_tab && '' && c_tab && 'FLC00001'
          && c_tab && '4000199999' && c_tab && '00010' && c_tab && '10021599' && c_tab && '1100'
          && c_tab && '1100PRCTR1' && c_tab && 'USD' && c_tab && '50000.00' && c_tab && '84.50'
          && c_tab && '4225000.00' && c_tab && '20.05.2026' && c_tab && '1900005001'
          && c_tab && '2026' && c_tab && '1900005002' && c_tab && '2026' && c_tab && '200100'
          && c_tab && 'V0' && c_tab && 'USER01' && c_tab && '15.05.2026'.
  APPEND lv_ln TO lt_out.

  write_template 'ZLC_TMPL_3_FOREIGN_LC.txt'.

* ================= File 4 : Long Texts 46A / 47A =================
  REFRESH lt_out.
  lv_ln = 'LCINTNUM' && c_tab && 'LCDOCNO' && c_tab && 'TDID' && c_tab && 'LINE_NO'
          && c_tab && 'TEXT_LINE'.
  APPEND lv_ln TO lt_out.
  lv_ln = 'Internal LC No. (or use LCDOCNO)' && c_tab && 'External LC No. (if no LCINTNUM)'
          && c_tab && 'Text ID (Z46A / Z47A)' && c_tab && 'Line No. (order within the text)'
          && c_tab && 'Text Line (max 132 chars)'.
  APPEND lv_ln TO lt_out.

  lv_ln = '0010000141' && c_tab && '' && c_tab && 'Z46A' && c_tab && '1'
          && c_tab && '1. Bill of Exchange for 100% of Basic, 100% Taxes and Duties of Invoice Value Less TDS plus'.
  APPEND lv_ln TO lt_out.
  lv_ln = '0010000141' && c_tab && '' && c_tab && 'Z46A' && c_tab && '2'
          && c_tab && '   additional interest and GST. Drawn at 90 Days Usance from date of Invoice.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '0010000141' && c_tab && '' && c_tab && 'Z46A' && c_tab && '3'
          && c_tab && '2. Original Invoice.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '0010000141' && c_tab && '' && c_tab && 'Z46A' && c_tab && '4'
          && c_tab && '3. Delivery Challan'.
  APPEND lv_ln TO lt_out.
  lv_ln = '0010000141' && c_tab && '' && c_tab && 'Z46A' && c_tab && '5'
          && c_tab && '4. Invoice of Additional Interest against 90 days usance.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '0010000141' && c_tab && '' && c_tab && 'Z47A' && c_tab && '1'
          && c_tab && '1. All Documents shall bear the LC Number.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '0010000141' && c_tab && '' && c_tab && 'Z47A' && c_tab && '2'
          && c_tab && '2. Invoice should show PO No., Goods description, quantity, Unit price and total amount.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '0010000141' && c_tab && '' && c_tab && 'Z47A' && c_tab && '3'
          && c_tab && '3. All Documents should be submitted with Original.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '0010000141' && c_tab && '' && c_tab && 'Z47A' && c_tab && '4'
          && c_tab && '4. Dispatches prior to the LC date also allowed for claim.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '0010000141' && c_tab && '' && c_tab && 'Z47A' && c_tab && '5'
          && c_tab && '5. Discounting Interest for 90 days @ 6.97% p.a. to SMSL Account.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '0010000141' && c_tab && '' && c_tab && 'Z47A' && c_tab && '6'
          && c_tab && '6. Except as otherwise expressly stated, this credit is subject to UCP 600.'.
  APPEND lv_ln TO lt_out.

  write_template 'ZLC_TMPL_4_LONGTEXT.txt'.

* ================= File 5 : ATTACHMENTS - naming guide ================
* this block is new added - not an upload file, just the instructions
* to hand over to the client along with the other templates
  REFRESH lt_out.
  lv_ln = 'LC ATTACHMENTS - HOW TO PREPARE THE FOLDER'.
  APPEND lv_ln TO lt_out.
  lv_ln = '======================================================'.
  APPEND lv_ln TO lt_out.
  lv_ln = ''.
  APPEND lv_ln TO lt_out.
  lv_ln = 'There is NO Excel file for attachments. Put every document in ONE folder'.
  APPEND lv_ln TO lt_out.
  lv_ln = 'and rename each file as shown below. The program reads the folder and'.
  APPEND lv_ln TO lt_out.
  lv_ln = 'works out which LC the document belongs to from its NAME.'.
  APPEND lv_ln TO lt_out.
  lv_ln = ''.
  APPEND lv_ln TO lt_out.
  lv_ln = 'NAME FORMAT :   <InternalLCNo>_<DocType>.<extension>'.
  APPEND lv_ln TO lt_out.
  lv_ln = ''.
  APPEND lv_ln TO lt_out.
  lv_ln = '  0010000141_PO.pdf     Purchase Order copy for LC 0010000141'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  0010000141_PI.pdf     Proforma Invoice copy for LC 0010000141'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  0010000141_EX.pdf     Bank issued LC copy (BK also accepted)'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  0010000141_OD.pdf     Any other supporting document (OT also accepted)'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  0010000141_AL.pdf     Amendment Letter'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  0010000141_BC.pdf     Bank Closure Confirmation (Closed LC)'.
  APPEND lv_ln TO lt_out.
  lv_ln = ''.
  APPEND lv_ln TO lt_out.
  lv_ln = 'MORE THAN ONE FILE OF THE SAME TYPE :'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  0010000141_PO1.pdf    first PO copy'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  0010000141_PO2.pdf    second PO copy'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  Anything after the 2-character type is ignored by the program.'.
  APPEND lv_ln TO lt_out.
  lv_ln = ''.
  APPEND lv_ln TO lt_out.
  lv_ln = 'RULES'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  1. The LC number must be the 10-digit INTERNAL number WITH leading'.
  APPEND lv_ln TO lt_out.
  lv_ln = '     zeros, exactly as it appears in SAP (0010000141, not 10000141).'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  2. Only PO, PI, EX, OD, AL, BC (and old BK, OT) are accepted.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  3. Any file that does not follow the format is listed in the log'.
  APPEND lv_ln TO lt_out.
  lv_ln = '     as skipped - nothing is guessed, nothing is loaded wrongly.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  4. Keep every document in ONE folder. Sub-folders are not read.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  5. Any file type is accepted (PDF, JPG, PNG, XLS...). PDF is best.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  6. Keep the files small. Scanned copies at 150 dpi are enough and'.
  APPEND lv_ln TO lt_out.
  lv_ln = '     make the upload far quicker.'.
  APPEND lv_ln TO lt_out.
  lv_ln = ''.
  APPEND lv_ln TO lt_out.
  lv_ln = 'HOW TO RUN'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  1. Run the program with Test Run ticked and the folder selected.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '     The log will show, per file, whether it was matched to an LC and'.
  APPEND lv_ln TO lt_out.
  lv_ln = '     whether it could be read. Nothing is saved.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  2. Fix the names of any file reported as skipped, and re-run the'.
  APPEND lv_ln TO lt_out.
  lv_ln = '     test until the log is clean.'.
  APPEND lv_ln TO lt_out.
  lv_ln = '  3. Untick Test Run and execute. Re-running later is safe - a file'.
  APPEND lv_ln TO lt_out.
  lv_ln = '     already attached to that LC is skipped, not duplicated.'.
  APPEND lv_ln TO lt_out.
  lv_ln = ''.
  APPEND lv_ln TO lt_out.
  lv_ln = 'NOTE : File names carry the legacy LC number. When the LC is loaded in'.
  APPEND lv_ln TO lt_out.
  lv_ln = '       the same run, the program changes it to the new SAP number itself.'.
  APPEND lv_ln TO lt_out.

  write_template 'ZLC_TMPL_5_ATTACHMENT_README.txt'.

  MESSAGE 'All template files have been created on your desktop.' TYPE 'S'.

ENDFORM.

*&---------------------------------------------------------------------*
*Text elements
*----------------------------------------------------------------------*
* B00  Company Code
* B01  File 1 - LC (Header + PO Items + Terms + Vendor Bank)
* B02  File 2 - BoE (Header + Invoice Items)
* B03  File 3 - Foreign LC Acceptance
* B04  Run Options
* B05  File 4 - Long Texts 46A / 47A
* B06  File 5 - Attachments (folder scan)          <- this line is new added
*
* P_BUKRS   Company Code
* P_LCFILE  File 1 - LC
* P_BOFILE  File 2 - BoE
* P_FLC     File 3 - Foreign LC Acceptance
* P_TXTFL   File 4 - Long Texts 46A / 47A
* P_ATTDIR  Attachment folder                      <- this line is new added
* P_ATTSUB  Also tick PO Copy / PI Copy on the LC  <- this line is new added
* P_TEST    Test Run (no database update)
* P_KEEPN   Keep legacy LC number (else generate new)
* P_CHKFI   Validate FI document numbers in BKPF
* P_DERIV   Derive blank columns from the PO
* P_TEMPL   Only download templates (with example rows)
* P_LOGFL   Download log to file (optional) y code h ek ban tha phle se
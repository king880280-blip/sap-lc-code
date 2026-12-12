# ZLCT01 (LC creation) - UAT tracker plan (08.11.2026)

Program: ZICG_PRG_APLC_008 (TSTC/System Status se confirm, start screen 107).
DEV code downloaded: Desktop\LC_DEV_0811 (17 objects). Zip (24.10) se logic same hai, sirf comments ka encoding alag.
Scope abhi: sirf LC creation. BoE (18, 19) aur FLC nahi. Request Slip report ZICG_RPT_LC_REQ (4, 8, 22) baad mein.

## A. Sirf code change (upload ke liye ready kar sakte hain)
| # | Point | Kahan | Change |
|---|---|---|---|
| 12 | New LC pehle | PBO line 1130 (ALV_0107) | sort LCINTNUM `up` -> `down` |
| 17 | Bank letter mein HSN nahi | F01 BUILD_LTR_45A (line ~10733) | `; HSN CODE: ...` append hatana |
| 20 | Ext LC (Accepted by Bank) mail subject | F01 line 4533 | Subject = LC no + Vendor Name + Ext LC No + Issuing Bank + Site (plant) name |
| 7 | Year-wise LC number (BG jaisa) | PAI FORM GET_NEXTNUM (line 997) + F01 1067/1402/1882 | NUMBER_GET_NEXT mein `toyear` = FY (April-March). **SNRO config bhi chahiye**: ZCS_LCNUM par To-year flag + har FY ka interval |
| 6 | Credit Mode aur Usance mandatory | F01 VALIDATE_LC_ACTION (~5900-5980) | khaali ho to error message (aur screen 105 par required flag) |
| 23 | Confirmation default "Without" | PBO_10 INIT_FIELDVALUES | naye LC par CONFIRM_INST default "Without" |
| 2 | Dropdown mein blank nahi | PBO_10 / INIT_0105 | har dropdown ka default value (blank line hatane ke liye screen par Required bhi) |

## B. Screen painter (SE80, graphical) wale
| # | Point | Screen |
|---|---|---|
| 1 | Initial screen BG jitni wide | 107 |
| 3 | "List of Attachments" heading + list theek | attachments screen |
| 5 | Required fields highlight | 101/102/105 (Required attribute) |
| 9 | Amount of Material se "INR" hatana | 102 |
| 11 | Tab text "Release" -> "Release History" | 100 tabstrip |
| 15 | "Required Date" -> "LC Required Date" | 101 |
| 21 | 46A/47A ke baad Save button | 105 / long-text popup |
| 25 | Search External LC No se | 107 naya field + PBO filter code |

## C. Aapse confirm karna hai
- 13 "Correct all LC statuses": kaunsa status galat dikh raha hai (screen/LC no)?
- 14 "45A PO subject se": PAI_101 mein PO item text se pehle se aata hai. "PO subject" = PO header text? kaunsa text ID?
- 16 Finance mein opening bank branch grey: House Bank status 03 (Applied) aur Live par jaan-boojh kar lock hai; branch BNKA se aata hai (display). Kis status par edit chahiye?
- 24 ZLCT03 Live LC: abhi sirf Finance (99) ko Live LC dikhti hain, baaki sab ko blank. Kis level ko dikhani hain?
- 10 GST % open: abhi dropdown ZLC_GST_RATE master se. Free typing chahiye ya master mein rates add karne hain?
- 7: FY wise number ka format (jaise 2026000001)? SNRO kaun karega?

## D. Baad mein (dusra program)
- 4, 8, 22 Request Slip (ZICG_RPT_LC_REQ) | 18, 19 BoE

## Status 08.11.2026 (shaam)
- User: Group A approve. #7 (LC number) user khud karega. #10 GST open (master table rahegi). Group C points user client se discuss karega. B/D baad mein.
- Patched (local, NOT uploaded): Desktop\LC_PASTE_0811 -> TOP (#20 gv_mail_sub_lng), F01 (#17 HSN, #20 subject + set_message_subject, #6 credit mode/usance, #10 GST master check off), PBO (#12 sort down), PAI_102 (#10).
- Pending: #23 (CONFIRM_INST domain value 'Without' SE11 se dekhna), #2 (dropdown blank - SAP mein test). SAP session logout ho gaya, user login chahiye (110 upload).
- 08.11 19:06: Group A (#12,#17,#20,#6,#10,#23 WITHOUT,#2 required=2) uploaded + ACTIVATED in DEV 110 (8 includes: TOP,F01,PBO,PBO_10,PBO_101,PBO_102,PBO_103,PAI_102), 0 errors. Pending: test in 120.
- 08.11 19:57 Test 120 (maker, create screen, kuch save nahi kiya): #12 PASS (240 top), #2 PASS (LC Category, Vertical, Confirmation, Credit Mode - no blank), #23 PASS (WITHOUT default), #10 PASS (CGST 7 accepted). NOT tested yet: #6 (SEND validation), #17 (bank letter PDF), #20 (accept mail subject) - full flow / test LC chahiye.
- 08.11 20:15 Test LC 0010000241 (120, user DEVHANAAP, DOM, PO 4000189176, amt 1,00,000 + CGST/SGST 9, attachments PO_COPY_TEST/PI_COPY_TEST from Desktop\LC_TEST_0811). #6 PASS: SEND bina Credit Mode -> 'Credit Mode is mandatory', bina Usance Period -> 'Usance Period (days) is mandatory'. LC sent to Checker (status Pending Checker Approval). Next: SU3 ZZLC_REL switch (user permission pending).
- 08.11 22:30 #7 DONE (Option A, no year flag): SNRO 120 ZCS_LCNUM subobject 1000 intervals 26/27/28/29 = 2026000001-2026999999 ... 2029999999. Old interval 01 hat chuka tha (user/AnyDesk side). PAI GET_NEXTNUM: nr_range_nr = GJAHR+2(2) + saaf error msg; uploaded+activated 110 (PAI last changed 24.10 tha). T001-PERIV 1000 = V3 (Apr-Mar). Test: create-with-ref draft LC 2026000001 created in 120 (PO grid draft ke baad khaali dikha - check karna). QAS/PRD: intervals 26-29 alag se banane honge.
- 08.11 23:15 DONE in DEV 110 (activated) + seen in 120 classic: #11 PF0100 REL_HIST text/icon text/info = Release History; #15 screen 100 label %#AUTOTEXT008 = LC Required Date; #3 TXT_ATT_LIST 'List of Attachments:' + PO/PI/ExtLC/Amend/Other checkboxes 2 lines (cols 26/50); screen 100 re-org to ~160 cols (43P/43T to C134, 49 to L9 C134, Req Date L5 C89/C115, box2 len 73, Parties box 160 + fields vis 137-140, tabstrip 160). Gneux (Screen Painter) permission granted. Pending: #9 (INR kahan? screen 102 labels mein nahi), #1 (screen 107 wide), #25, #21, #5.
- 09.11 07:47 #9 DONE: ZICG_RPT_LC_REQ (Request Slip) 'Amount of Material' row - INR LC mein currency prefix hataya (foreign mein rehta hai). Uploaded+activated 110, tested 120 LC 241: '1,00,000.00'. Pending: #1 (screen 107 wide), #25 (search Ext LC), #21 (46A/47A save), #5 (required highlight text fields); C: 13,14,16,24; D: 4,8,22,18,19.
- 09.11 08:22 #25 DONE: screen 107 - filter frame H7, CC_ALV L9 H17, naya field ZICG_TA_MMLCAPPL-LCDOCNO (L7 C21 vis25) + text TXT_EXTLC 'External LC No'; PBO ALV_0107 filter 'lcdocno NP *x*' (contains, case-insensitive). Activated 110, tested 120 ('test0811' -> LC 241; Reset clears). Internal LC No From/To fields bhi rakhe hain.
- 09.11 09:03 #1 DONE: screen 107 BG (ZIBS_BANK_GUARANTEE_PROCESS 0200: box 142, C_ALV_LIMIT 178x20, editing 27x187) jaisa - editing size 27x187, filter box 142, CC_ALV 178x19 (L9). Activated 110, seen in 120 classic (list ~full width). Pending B: #21 (46A/47A save), #5 (required text fields highlight). C: 13,14,16,24. D: 4,8,22,18,19.

## #21 46A/47A Save button - DONE (09.11.2026)
- New screen 0903 (modal, CC_LTXT custom control 134x19, OK_0903), GUI status PF0903 (dialog box: LTSAVE "Save" Ctrl+S, LTCANC "Cancel" F12), title 903 (&1).
- Code: TOP (go_ltxt_* data), F01 edit_lc_long_text (EDIT_TEXT commented, CALL SCREEN 0903; SAVE_TEXT/DELETE_TEXT same), PBO status_0903 + ltxt_editor_0903, PAI user_command_0903 + FORM free_ltxt_0903.
- DEV 110: pre-upload download == local base (TOP/PBO/PAI/F01), uploaded, all 6 objects activated, 0 errors. Backups: Desktop\LC_PASTE_0811\bak_before_21.
- Test 120 (LC 2026000001 draft): Save -> text persists on reopen; Cancel / window X -> no save; 47A same. Live LC 0010000241 display: read-only, only Cancel button.
- Test text added on draft 2026000001 46A: "PACKING LIST IN 2 COPIES".

## #5 Required fields highlight - DONE (09.11.2026 ~10:00)
- F01 FORM set_listbox_no_blank: text fields jo validate_lc_action SEND par check hote hain unpar screen-required = 2 (sirf nishaan, SAP khud block nahi karta; draft save pehle jaisa): BUKRS, GJAHR, LIFNR, LCAP_TRN-WAERS, ZZREQ_DATE, EXPDATE, LASTSHIP, PLACE_OF_EXPIRY, APPLICANT, CONSIGNEE, BENEFICIARY, DESC_OF_GOODS, SHIMPENT_FROM/TO, CHARGES, DOC_PRESENT; USANCE_DRAFTS + ZZUSNC_DAYS sirf LC type U.
- DEV 110 pre-download == base, uploaded, activated. Backup Desktop\LC_PASTE_0811\bak_before_5.
- Test 120 classic (draft 2026000001): 31D Place of Expiry khaali kiya -> required tick dikha, Enter par error nahi. Exit bina save.
- Note: classic theme mein nishaan sirf KHAALI field par dikhta hai (SAP standard). Table control (PO LC amount) aur 46A/47A buttons is mein nahi.

## 09.11.2026 ~12:50 - Real data bank letter test + #21 wrap fix
- #21b: popup ab get/set_textstream (string). Paragraph = Enter; lamba paragraph 132 par shabd ke beech todkar continuation lines (tdformat blank) -> bank letter mein galat line break nahi. FORM ltxt_para_to_lines (F01 end). TOP gv_ltxt_str. Activated 110 (backup bak_before_21b). Note: is release mein condense( ) IS INITIAL aur find( occ = -1 ) nahi chalte.
- LC 2026000001 (120): real 46A (6 pts) / 47A (7 pts + SBI IFB address) se full flow 01->02->99->95->97 cleared -> 99 BANKLTR. PDF: Desktop\LC_TEST_0811\LC_Bank_Letter_2026000001.pdf. Formatting OK (numbering, address lines, wrap). Observations: row page break nahi hota (46A page 2 par, page 1 ka neeche khaali); footer akela page 3; continuation lines hanging indent nahi; bold (point 6) support nahi.
- SU3 ZZLC_REL wapas 01. SAP GUI ek baar crash hua (dialog band kiya, email nahi bheja).

## 09.11.2026 ~17:35 - Bank letter layout fix DONE
- F01 build_lc_bank_letter_pdf: lambi row page ke beech split (DO loop + new FORM ltr_draw_row), footer threshold 200 -> 180, pdf_wrap_multi hanging indent ("1. " ke baad lines indent, bina-number paragraph pichhle indent par). Backup bak_before_ltr. Activated 110, 0 error.
- Test 120 LC 2026000001: Desktop\LC_TEST_0811\LC_Bank_Letter_2026000001_v2.pdf = 2 pages (pehle 3), 46A page 1 se page 2 continue, footer page 2, address lines indent. SU3 ZZLC_REL wapas 01.

## 09.11.2026 ~21:15 - #8 Request Slip headings highlight (BG jaisa) DONE
- ZICG_RPT_LC_REQ: add_section colour col 4 -> col 1 (BG ZIBS_RPT_BG_REQ_SLIP jaisa col_heading int 1); FIELD_NAME column emphasize C100 hataya (sirf heading rows rangeen). Backup bak_before_8. Activated 110, seen 120 (LC 241).
- #4: Maker ko Request Slip button (Shift+F12) se slip khulta hai (test 241). SEND ka slip-mail sirf next level (Checker) ko jaata hai - matlab client se confirm karna.
- #22: ALV Excel icon (in-place) is PC par Office "not activated" popup + khaali grid. Local Office issue lagta hai; proposal: apna Excel download button (mail wala formatted XLS). Pending user decision.

## 14.11.2026 - #4, #19, #22, tracker
- #4: F01 fetch_lc_mail_id_new - Maker (gv_min_lvl) CC in every SEND/approval mail (when TO is not maker). Activated 110 (backup bak_before_4). Not yet tested via a real SEND.
- #19: BoE ZICG_PRG_APLC_005 screen 0200 %#AUTOTEXT024 "Open_Balance" -> "Invoice_Amount"; ZICG_INC_APLC_005_PAI_200 line 85 message "exceeds its Invoice Amount". Activated 110 (backup bak_before_19). Not tested on screen.
- #18: explanation only (LC Balance After = LC realised - BoEs already raised (non-rejected) - BoE total selected).
- #22: tested 120 LC 241: List > Export > Spreadsheet gives correct xlsx (Desktop\LC_TEST_0811\SLIP_EXPORT.xlsx). Toolbar Excel icon = in-place Excel, depends on local Office (blank on this PC).
- Tracker with remarks: Downloads\LC FINAL UAT TRACKER - Carvsol remarks 14.11.2026.xlsx (col E). Queries for client: 13, 14, 16, 24.
- 14.11 09:30 TESTS (DEV 120): #19 PASS - ZBOE_CR LC 0010000241 screen 200 column "Invoice Amount" (open MIRO 5100000033/34 on PO 4000189176; BoE not submitted). #4 PASS - new LC 2026000011 (copy of 241, PO 4000189176 Rs 10,000, PI TESTPI1411) SEND: SOST "LC : 2026000011 Approval Request" to tsad2@sol.com + a.kadir1@arvsol.com (level 02) + abc@gmail.com (maker level 01 = CC). LC 2026000011 left Pending Checker Approval. SU3 ZZLC_REL = 01.

## 14.11.2026 - LC user/vertical release (BG jaisa) - DEV 110, TR SMDK916729
- New table ZLC_USR_VERT (copy of ZIBS_BG_USR_VERT: UNAME, BUKRS, ZZVERTICAL, REL_LEVEL, NAME, EMAIL_ID), pkg ZCS, SM30 FG ZLC_USR_VERT, event 01 ZZ_USRVERT_CHK (LZLC_USR_VERTF01).
- ZLC_REL_STRG: event 01 ZZ_RELSTRG_CHK added (LZLC_REL_STRGF01).
- Program: LOAD_LC_USER_VERT (SU3 ZZLC_REL only in SMD/SMQ = test mode all), GET_USER_RELEASE_LEVEL/CURR_RELEASE_LEVEL_LC from table, list filter by bukrs/vertical (PBO after get_lc_current_versions), SEND check vertical/bukrs, FETCH_MIN_MAX extra tier (blank bukrs + vertical), all 8 mail SELECTs -> LC_MAIL_BY_LVL (ZLC_USR_VERT, fallback ZICG_TA_LC_MAIL).
- Backup: Desktop\LC_PASTE_0811\bak_before_usrvert. Not changed: BoE ZICG_INC_APLC_005_PAI_200 mail, Audit note (level 04), vendor-mail CC finance - still ZICG_TA_LC_MAIL.
- Test in 120 pending.
- 120 TEST OK (14.11): param mode list same; no table row -> "User not maintained in ZLC_USR_VERT"; row CARVSOL/1000/INFRA -> only INFRA LCs; level 02 list = INFRA pending checker; approve LC 2026000011 -> SOST maker CC maker.infra@test.com (new table), TO test99 (fallback old table). FK check on vertical works. SU3 ZZLC_REL restored 01. Test rows in 120 ZLC_USR_VERT: CARVSOL 02 INFRA, CARVSOLABAP 01 INFRA.

# ZLCT01 - Group A test report (08.11.2026)

DEV SMD: code client 110 mein upload + activate (8 includes: TOP, F01, PBO, PBO_10, PBO_101, PBO_102, PBO_103, PAI_102), 0 error. Koi TR release nahi.
Test: client 120, user CARVSOL. Test LC **0010000241** (DOM, PO 4000189176, LC Amount 1,00,000 + CGST/SGST 9% = 1,17,900, vendor ARHAN POWER PVT LTD) -> Live (Ext LC EXTTEST0811).
Test files: Desktop\LC_TEST_0811 (PO/PI/EXT copy test txt + LC_Bank_Letter_0010000241.pdf).

| # | Change | Result | Kaise dekha |
|---|---|---|---|
| 12 | Naya LC upar | PASS | List mein 0010000241 / 240 sabse upar (descending) |
| 2 | Dropdown mein blank nahi | PASS | LC Category, Vertical, Confirmation (49), Credit Mode - blank line nahi (Fiori aur classic theme dono) |
| 23 | Confirmation default WITHOUT | PASS | Naye LC mein 49 = WITHOUT; bank letter mein bhi WITHOUT |
| 10 | GST % open | PASS | CGST 7% (master mein nahi) - koi error nahi; CGST 9 -> SGST 9 auto |
| 6 | Credit Mode + Usance Period mandatory | PASS | SEND: "Credit Mode is mandatory (Terms and Conditions)", phir "Usance Period (days) is mandatory for Usance LC" |
| 17 | Bank letter mein HSN nahi | PASS | PDF 45A: "...AS PER PO NO. 4000189176 DT 13/07/2026; PI NO. TESTPI0811 DT 08/11/2026 / INCOTERM 2020: DPU" - HSN nahi |
| 20 | Accept mail subject | PASS | BCST_SR-SUBJECT: "LC : 0010000241 Accepted by Bank - ARHAN POWER PVT LTD - Ext LC No: EXTTEST0811 - BONAR - BANK O..." (site naam end mein, screen par kata). SOST "Doc. Title" column sirf 50 char wala title dikhata hai |

Flow: Maker 01 SEND -> Checker 02 Approve -> Finance 99 (BONAR, CC TESTCC0811) Save&Send -> 95 Approve -> 97 Approve -> 99 Bank Letter + Send to Bank -> Accept -> Live.
SU3 ZZLC_REL step-wise badla (user OK se), end mein wapas **01**. ZZBG_REL 01 / ZZBOE_REL 06 / ZZFLC_REL 99 nahi chhede.

Observations (code change nahi kiya):
- #16: Finance Details mein "Branch" field grey hai - ye House Bank (BNKA) se display hota hai (BONAR -> NAGPUR). Shayad client yahi bol raha hai.
- #11: Screen par flag button "Release (Ctrl+F2)" Release History popup kholta hai - "Release History" naam wala point yahi ho sakta hai.
- SEND / BANK ke liye screen par alag button nahi mila; command field mein function code SEND / BANK se chalaya.
- Mails SOST mein 'Sent' (SMTP 250 OK). Accept mail abc@gmail.com ko gaya - ZICG_TA_LC_MAIL ke addresses dekh lena (real gmail).

## #21 46A/47A Save button - DONE (09.11.2026)
- New screen 0903 (modal, CC_LTXT custom control 134x19, OK_0903), GUI status PF0903 (dialog box: LTSAVE "Save" Ctrl+S, LTCANC "Cancel" F12), title 903 (&1).
- Code: TOP (go_ltxt_* data), F01 edit_lc_long_text (EDIT_TEXT commented, CALL SCREEN 0903; SAVE_TEXT/DELETE_TEXT same), PBO status_0903 + ltxt_editor_0903, PAI user_command_0903 + FORM free_ltxt_0903.
- DEV 110: pre-upload download == local base (TOP/PBO/PAI/F01), uploaded, all 6 objects activated, 0 errors. Backups: Desktop\LC_PASTE_0811\bak_before_21.
- Test 120 (LC 2026000001 draft): Save -> text persists on reopen; Cancel / window X -> no save; 47A same. Live LC 0010000241 display: read-only, only Cancel button.
- Test text added on draft 2026000001 46A: "PACKING LIST IN 2 COPIES".

# LC / BoE / FLC - Release Strategy, Users, Mail (BG jaisa) - Final Plan
Date: 14.11.2026 | DEV 110 (dev), DEV 120 (test) | TR: SMDK916729 (release user karega)

## A. Decisions (user ke saath tay hue)

| # | Decision |
|---|---|
| D1 | BG jaisa design: user Company + Vertical wise, release strategy Company + Vertical wise |
| D2 | **Ek hi user table** `ZLC_USR_VERT` - LC, BoE, FLC teeno ke liye (Maker, Checkers, Finance 99, Fin Checker 95, Auditor 97) |
| D3 | **Ek hi strategy table** `ZLC_REL_STRG` + naya key field **PROCESS** (LC / BOE / FLC) |
| D4 | BoE/FLC route: Maker -> Checkers (Min..Max, ZBOE_REL_LVL order) -> Finance 99 -> Site (plant-wise) |
| D5 | Amount ke hisaab se strategy **nahi** |
| D6 | Approver = **usi vertical ka koi bhi** user us level ka (specific LC approver nahi) |
| D7 | Site posting users plant-wise `ZBOE_SITE_USER` (alag table, level ki zarurat nahi) |
| D8 | **Koi fallback nahi** - mail sirf ZLC_USR_VERT se; na mile to message "No mail ID maintained for level XX (ZLC_USR_VERT)" |
| D9 | Limit: ek user ka level saari rows mein **same** (Option 1) - SM30 check se roko. Alag role = alag SAP user |
| D10 | Level master tables jaise hain: LC = ZLC_REL_LVL, BoE/FLC = ZBOE_REL_LVL (structure change nahi) |
| D11 | SU3 parameters (ZZLC_REL / ZZBOE_REL) sirf DEV/QAS (SMD/SMQ) test mode; PRD mein sirf table |
| D12 | Audit Note mail (level 04) dead code - kuch nahi karna |

## B. Tables

### B1. ZLC_USR_VERT (bana hua, active)
Key: MANDT, UNAME, BUKRS (blank = sab), ZZVERTICAL (ALL = sab) | REL_LEVEL, NAME, EMAIL_ID
SM30 check (LZLC_USR_VERTF01 / ZZ_USRVERT_CHK) - **add karna:**
- Ek user ki saari rows mein REL_LEVEL same (D9)
- Level 99/95/97 ya ZLC_REL_LVL ya ZBOE_REL_LVL mein ho (BoE ka koi alag level ho to)
- Email mandatory (D8 - mail ka source yahi hai)

### B2. ZLC_REL_STRG (change)
Naya key field PROCESS (CHAR 4: LC / BOE / FLC) -> SE14 adjust (data rahega) -> TMG regenerate -> event 01 check update.
**Har client (DEV 120 / QAS / PRD) mein purani rows ka PROCESS = 'LC' karna.**
Lookup order (har process): Company+Vertical -> blank Company+Vertical -> Company+blank Vertical -> (FLC ho to wahi BOE ka) -> warna poori chain.
SM30 check: LC rows ke levels ZLC_REL_LVL mein, BOE/FLC ke ZBOE_REL_LVL mein.

### B3. ZBOE_SITE_USER (jaisa hai) - UNAME + WERKS

### B4. ZBOE_REL_LVL (sirf data check) - level numbers LC jaise (02 Checker, 99 Finance, site = IS_FINAL). User par ZZBOE_REL = 06 hai - 06 kya hai DEV mein dekhna.

## C. Program kaam - order mein (har step ke baad DEV 120 test)

### Step 1 - LC finish (ZICG_PRG_APLC_008)
- LC_MAIL_BY_LVL: fallback (ZICG_TA_LC_MAIL) hatao; khaali ho to message (D8)
- Strategy read: PROCESS = 'LC' (B2 ke baad)
- Vendor mail Finance CC (GET_VENDOR_MAIL_DEFAULTS) -> ZLC_USR_VERT level 99 usi vertical ka
- SM30 same-level check (B1)
- Test: list/approve/mail jaisa aaj kiya + SM30 check

### Step 2 - ZLC_REL_STRG PROCESS field (B2)

### Step 3 - BoE (ZLC_BOE_APPROVAL + ZICG_PRG_APLC_005 + ZLC_BOE_MAIL_INC)
- User level: ZLC_USR_VERT (ZZBOE_REL sirf test mode); Company '1000' hardcode hatao
- Site user: ZBOE_SITE_USER mein ho to apne plants ki Pending Site Posting post kar sake
- Route: ZLC_REL_STRG (BOE) Min..Max checkers -> 99 -> site level
- List: Maker = apne Company+Vertical ki saari BoE; approver = apne level + Company+Vertical; Site = apne plant
- Edit (rejected BoE): sirf creator ya usi vertical ka Maker (pt 5/7)
- Approve se pehle: agla level site hai aur plant ka site user mapped nahi -> **approve roko** (pt 6)
- Submit mail: '02' hardcode hatao -> route ka pehla level (bug)
- Mail matrix (sab ZLC_USR_VERT, BoE ke LC ka vertical + company):

| Event | TO | CC |
|---|---|---|
| Submit / Resubmit | route ka pehla level | Maker |
| Approve (agla approver) | agla level | Maker |
| Approve (agla = Site) | plant ke site users (ZBOE_SITE_USER, SU01 email) | Maker |
| Reject | Maker (creator) | is BoE ke pehle approvers (ZLC_BOE_REL_HIST) |
| Posted | Maker | is BoE ke approvers (history) |
- Reject ka duplicate SAP-inbox mail (NOTIFY_OPS_REJECTION) hatao

### Step 4 - FLC (ZICG_PRG_APLC_FLCACPT) - BoE jaisa hi
- ZZBOE_REL -> ZLC_USR_VERT; route ZLC_REL_STRG (FLC, na mile to BOE)
- FETCH_FLC_MAIL_ID / Finance '99' hardcode -> ZLC_USR_VERT vertical-wise; site mail ZBOE_SITE_USER
- Same mail matrix

## D. Har step se pehle
1. Sophos VPN + DEV 110 / 120 login (user karega)
2. DEV se current code download -> local se compare -> backup -> patch
3. Upload (Allow sirf apni file, Remember untick), activate, TR SMDK916729
4. DEV 120 test, notes update

## E. Go-live checklist (user / functional)
- QAS/PRD: ZLC_USR_VERT mein saare users (email ke saath), ZLC_REL_STRG rows (LC/BOE/FLC), ZBOE_SITE_USER plant mapping
- Purani ZLC_REL_STRG rows ka PROCESS = LC
- SNRO ZCS_LCNUM intervals (pehle se pending)
- TR release - user

## F. Client se confirm (open)
- Koi user ek vertical mein Maker aur doosre mein Checker? (haan ho to Option 2 - level vertical-wise, bada kaam)
- ZZBOE_REL = 06 kaunsa level hai / ZBOE_REL_LVL entries

## Progress
- 14.11 17:35 Step 1 code DONE + active in DEV 110 (TR SMDK916729): LC_MAIL_BY_LVL fallback removed (popup "No mail ID maintained for level XX / Vertical YY"), vendor mail Finance CC from ZLC_USR_VERT, SM30 ZZ_USRVERT_CHK: email mandatory + same level per user (screen + DB rows). Backup bak_before_nofallback.
- Test pending in 120 (110 has no ZIBS_BG_VERTICAL data). Also check: FK on ZZVERTICAL may reject 'ALL' (ALL not in vertical master) - verify in 120.
- ZBOE_REL_LVL empty in 110 - read in 120.
- 14.11 19:07 DEV 120 test (nothing saved):
  - ZBOE_REL_LVL (120): 01 MAKER step 10 | 02 CHECKER 20 | 99 FINANCE 30 | 06 SITE 40 IS_FINAL=X. So ZZBOE_REL 06 = SITE (open point F closed).
  - SM30 ZLC_USR_VERT: blank vertical -> "Vertical is mandatory" OK; CARVSOL second row level 01 (DB has 02) -> "has Level 02 in another row" OK; empty email -> "Email ID is mandatory" OK.
  - **ALL rejected by FK**: "Entry ALL does not exist in ZIBS_BG_VERTICAL (check entry)". Fix in DEV 110 (120 = no repository change, TK730): SE11 ZLC_USR_VERT > ZZVERTICAL foreign key > untick "Check required" (F4 stays; ZZ_USRVERT_CHK already validates master/ALL) > activate > TMG regenerate if needed. Same check needed on ZLC_REL_STRG-VERTICAL? (that one has no ALL, ok).
  - 14.11 19:38 DONE in DEV 110: SE11 ZLC_USR_VERT > ZZVERTICAL FK > "Check required" unticked > activated (no TR prompt = table already locked in its TR, SMDK916729). Test 110 SM30: ALL row passes Enter + all save checks; XYZ -> "Vertical XYZ does not exist in ZIBS_BG_VERTICAL" (our event 01). Nothing saved.
- 15.11 08:45 Step 2 DONE in DEV 110 (TR SMDK916729):
  - New data element ZLC_PROCESS (CHAR 4, label "Process", pkg ZCS).
  - ZLC_REL_STRG: new key field PROCESS (after MANDT) type ZLC_PROCESS; activated online (no SE14 needed); TMG regenerated (overview screen 0001 recreated, event 01 still works).
  - LZLC_REL_STRGF01 ZZ_RELSTRG_CHK rewritten: Process must be LC/BOE/FLC; LC levels from ZLC_REL_LVL, BOE/FLC from ZBOE_REL_LVL; 99 allowed as max; messages prefixed "Process / CoCd / Vertical".
  - F01 fetch_min_max_rel_level_lc: all 3 SELECTs have process = 'LC'.
  - Backup bak_before_step2, DEV download dl_1511 (matched local), script patch_step2.ps1.
  - Tested 110: Process XX -> "Process must be LC, BOE or FLC". Nothing saved.
  - **TODO 120 (and later QAS/PRD): existing ZLC_REL_STRG rows now have PROCESS blank -> LC will not find them (falls to safety net 01..99). Re-create them with PROCESS = LC (key field, so delete + new entry in SM30).**
- 15.11 08:46 DEV 120 ZLC_REL_STRG data migrated (SM30 Copy As + delete): now LC/1000/blank 01-03, LC/1000/INFRA 01-02, LC/1000/OTHERS 01-03. Old row 1000/MINING 01-02 (PROCESS blank) left as is: MINING is not in ZIBS_BG_VERTICAL in 120, so new check blocks copying it -> user to decide (add MINING to vertical master, or delete row). Saved in 120 without TR prompt.
- 15.11 08:49 120: vertical master has MINING-COA / MINING-MET (no plain MINING). User agreed: added LC/1000/MINING-COA 01-02 and LC/1000/MINING-MET 01-02, deleted old 1000/MINING row. Final 120 ZLC_REL_STRG: LC 1000 blank 01-03 | INFRA 01-02 | MINING-COA 01-02 | MINING-MET 01-02 | OTHERS 01-03.
- 15.11 08:56 F4 for ZLC_REL_STRG (DEV 110, TR SMDK916729): new domain ZLC_PROCESS (CHAR 4, fixed values LC / BOE / FLC), DE ZLC_PROCESS now uses it (SM30 shows dropdown). VERTICAL field data element changed ZLC_VERTICAL -> ZZVERTICAL (same CHAR 10) so FK to ZIBS_BG_VERTICAL works; FK "Vertical F4" with Check required ON (table has no ALL). Table active, TMG regenerated. Tested 110 SM30: dropdown LC/BOE/FLC, Vertical F4 list OK. Nothing saved.
  - LC mail "No mail ID" popup test still pending
- 15.11 09:18 **Step 3 BoE code DONE + active in DEV 110** (no TR prompt - objects already in TR). DEV download matched local 24.10 copies. Backup bak_before_step3, script patch_step3.ps1 (+ zbr_forms.abap, checker_approve.abap in scratchpad).
  - ZLC_BOE_MAIL_INC: new shared FORMs ZBR_LC_VERTICAL, ZBR_TEST_LEVEL (SU3 ZZBOE_REL only SMD/SMQ), ZBR_USER_LEVEL, ZBR_IN_SCOPE, ZBR_ROUTE (ZLC_REL_STRG BOE/FLC->BOE, tiers like LC; Min..Max checkers + 99 + final; no row = all levels), ZBR_NEXT_LEVEL (01 = first; level not in route -> next by ZSTEP), ZBR_LEVEL_MAIL (ZLC_USR_VERT, popup if none), ZBR_USER_MAIL (ZLC_USR_VERT else SU01), ZBR_SITE_MAIL (ZBOE_SITE_USER, popup if none), ZBR_HIST_MAIL (approvers CH/AP after last SB/RS).
  - ZLC_BOE_APPROVAL: CHECK_AUTHORITY via ZBR_USER_LEVEL (site-only user -> final level); FETCH_LIST no '1000', Company+Vertical scope (site user by plant); CHECKER_APPROVE route + block if next = Site and plant has no site user + mail TO next level/site CC maker; DO_BOE_POSTING CC approvers (not ZICG_TA_LC_MAIL 99); REJECT: NOTIFY_OPS_REJECTION removed, CC approvers; LOAD_LEVELS plants also for gv_is_site.
  - PAI_200: first level via ZBR_NEXT_LEVEL + maker scope check; FETCH_BOE_CHECKER_MAIL route first level (no '02') from ZLC_USR_VERT, CC maker.
  - Test pending in 120. Data needed: ZLC_REL_STRG BOE row(s); ZLC_USR_VERT users for BoE levels (02 checker, 99 finance); ZBOE_SITE_USER. Note: if LC uses level 03 for a user, ZBOE_REL_LVL must also have 03 or ZBOE_AP gives "level not maintained". SU3 ZZBOE_REL still overrides in DEV/QAS (remove it to test the table path). (needs an LC in approval).
  - Step 3 note: ZLC_USR_VERT SM30 check accepts levels 99 or ZLC_REL_LVL only; BoE 01/02 exist in ZLC_REL_LVL too, site 06 not needed (site users via ZBOE_SITE_USER).

### 2026-11-15 Step 3 test in 120 (partial)
- ZLC_REL_STRG 120: added BOE / 1000 / (blank vertical) / 02 / 02. Process dropdown pick works via keyboard (Down+Enter), mouse pick of item failed once.
- ZLC_USR_VERT 120: only CARVSOL (1000 INFRA 02, abc@gmail.com) and CARVSOLABAP (1000 INFRA 01). No 99 (Finance) user, devhanaap not maintained.
- ZBOE_SITE_USER 120: plants 1000, 1110, 1209, 1210, 1212 mapped (CARVSOL, CARVSOL_ABAP).
- ZBOE_AP as devhanaap: opens without dump, shows 1 request (Req 6, LC 0010000187, Pending SITE, Post button) -> SU3 test level path works for final/site user.
- Not yet tested: checker approve route (02 -> 99 -> site), mails, reject, maker scope in ZICG_APLC_T06. Needs a 99 user + checker test user decision from the user.
- 16.11 08:37 G3 fix (DEV 110, active): LZLC_REL_STRGF01 ZZ_RELSTRG_CHK - LC row Min must be 01 ("For LC, Min Release Seq must be 01 (Maker)"); BOE/FLC row Min 01 not allowed ("For BOE/FLC, Min must be a Checker level (not 01)"). DEV download dl_1611 = local (same). Backup bak_before_g3. 120 test pending.
- 16.11 08:43 Step 4 FLC (DEV 110, active, 0 errors): ZICG_PRG_APLC_FLCACPT_F01 only (DEV = local 24.10 copy, backup bak_before_flc, DEV download dl_1611). ZICG_TA_FLCREQ has no REL_SEQ -> single Checker stage kept (status 01), route decides WHICH checker levels.
  - determine_user_role: level ZLC_USR_VERT (ZZBOE_REL only SMD/SMQ test via ZFL_TEST_LEVEL); only-site user -> final level; any non 01/99/final level in ZBOE_REL_LVL = Checker.
  - select_flcreq_worklist: non-site roles filtered by Company+Vertical (LC vertical, ZFL_IN_SCOPE); Checker only if level in route (ZFL_CHK_ALLOWED). Pending With (01) = route first checker.
  - save_flc_request: maker scope check (msg "You are not authorized for Company/Vertical"); submit + resubmit mail TO route first checker (ZFL_FIRST_CHK) + Maker CC.
  - checker_decision: rej_level = gv_level; Finance approve blocked if plant has no ZBOE_SITE_USER (popup, before update); checker approve mail TO 99 + Maker CC.
  - finance_post: Finance CC from ZLC_USR_VERT 99 vertical-wise (ZICG_TA_LC_MAIL removed).
  - fetch_flc_mail_id -> ZFL_LEVEL_MAIL (ZLC_USR_VERT, popup if none); fetch_user_mail_id + site mail -> ZFL_USER_EMAIL (ZLC_USR_VERT else SU01); site fallback to ZICG_TA_LC_MAIL removed (popup).
  - New FORMs: ZFL_TEST_LEVEL, ZFL_USER_LEVEL, ZFL_LC_VERTICAL, ZFL_IN_SCOPE, ZFL_CHK_LEVELS (ZLC_REL_STRG FLC -> BOE tiers), ZFL_FIRST_CHK, ZFL_CHK_ALLOWED, ZFL_LEVEL_MAIL, ZFL_USER_EMAIL, ZFL_ADD_USER_MAIL.
  - 120 test pending (needs 120 login; FLC create needs a LIVE FRGN INFRA LC).

# Test Plan - LC + BoE release (DEV 120)  - 15.11.2026

Do IDs hain: **CARVSOL** (meri SAP window) aur **CARVSOL_ABAP** (aapki window).
Option 1 rule: ek user = ek level. Isliye har test se pehle SM30 `ZLC_USR_VERT` mein
level / vertical badlenge (neeche har test ke saath likha hai).

---------------------------------------------------------------------------
## 0. Taiyari (ek baar)

| # | Kya | Kyun |
|---|---|---|
| P1 | SU3: dono IDs se `ZZLC_REL`, `ZZBOE_REL`, `ZZFLC_REL` hatao, phir **logoff/login** | Parameter laga ho to code table ki jagah usko leta hai (DEV/QAS). SAP memory login par load hoti hai, isliye relogin zaroori. CARVSOL ka ZZLC_REL hat chuka hai; ZZBOE_REL 06 aur ZZFLC_REL 99 abhi baaki hain. |
| P2 | `ZLC_REL_STRG`: LC 1000/INFRA 01-02, LC 1000/OTHERS 01-03, BOE 1000/(blank) 02-02 | Hain (BOE row aaj daali) |
| P3 | Do LC chahiye: ek **INFRA** (PO 4000189334, MIRO 5105650604 ho gaya) aur ek **OTHERS** ka | Visibility test: INFRA user ko OTHERS ka nahi dikhna chahiye |
| P4 | `ZBOE_SITE_USER` mein BoE ke plant ka site user | Site step ke liye |
| P5 | Level 99 (Finance) ke liye ek ID chahiye -> wahi 2 IDs mein se ek ko 99 banayenge jab us step par pahunchenge | |

---------------------------------------------------------------------------
## A. LC (ZLCT01 / approval)

| # | Setup `ZLC_USR_VERT` | Kaun karega | Kya karna | Expected |
|---|---|---|---|---|
| L0a | CARVSOL 01 1000 INFRA | CARVSOL | LC header Company 1000, par PO **doosri company code** ka | Block: PO ki company LC ki company se alag (user ne bataya abhi ban raha hai = bug?) |
| L0b | CARVSOL 01 **1000** INFRA | CARVSOL | LC header mein **doosri company** (jaise 2100) | Block: user us company ke liye ZLC_USR_VERT mein maintained nahi |
| L1 | CARVSOL 01 INFRA, CARVSOL_ABAP 02 INFRA | CARVSOL | INFRA LC create + submit | Save ho, level 02 par jaaye |
| L2 | same | - | Mail check (SOST) | TO checker.infra@test.com (02 INFRA), CC maker |
| L3 | same | CARVSOL | OTHERS vertical ka LC banane ki koshish | Block: user OTHERS ke liye maintained nahi |
| L4 | CARVSOL 01 OTHERS (temporarily) | CARVSOL | OTHERS LC create + submit | Level 02 par jaaye; mail popup "No mail ID maintained for level 02 / Vertical OTHERS" (koi 02 OTHERS user nahi) |
| L5 | CARVSOL_ABAP 02 INFRA | CARVSOL_ABAP | Approval list kholo | **Sirf INFRA LC dikhe, OTHERS wala nahi** |
| L6 | same | CARVSOL_ABAP | INFRA LC approve | Strategy INFRA 01-02 -> agla level **99** (03 skip). Mail popup 99 INFRA user nahi (agar 99 nahi banaya) |
| L7 | CARVSOL_ABAP 02 **OTHERS** | CARVSOL_ABAP | List | Ab OTHERS LC dikhe, INFRA nahi |
| L8 | CARVSOL_ABAP 02 OTHERS | CARVSOL_ABAP | OTHERS LC approve | Strategy OTHERS 01-03 -> agla level **03** |
| L9 | CARVSOL_ABAP 02 **ALL** | CARVSOL_ABAP | List | INFRA + OTHERS dono dikhein |
| L10 | CARVSOL 99 INFRA (email ke saath) | CARVSOL | Finance list + approve INFRA LC | Sirf INFRA ka dikhe; approve ho; mail sahi |
| L11 | CARVSOL_ABAP 02 INFRA | CARVSOL_ABAP | Ek LC reject | Maker ko mail, status wapas |
| L12 | CARVSOL_ABAP row delete | CARVSOL_ABAP | Approval kholo | Error "user not maintained" |

---------------------------------------------------------------------------
## B. BoE (ZICG_APLC_T06 create, ZBOE_AP approve)

ZBOE_REL_LVL (120): 01 Maker | 02 Checker | 99 Finance | 06 Site (final).
Route = ZLC_REL_STRG BOE Min..Max checkers -> 99 -> Site.

| # | Setup | Kaun | Kya | Expected |
|---|---|---|---|---|
| B1 | CARVSOL 01 INFRA | CARVSOL | INFRA LC (live) par BoE create + submit | Pehla level route se = **02**; mail TO 02 INFRA, CC maker |
| B2 | CARVSOL 01 OTHERS | CARVSOL | INFRA LC par BoE | Block "not authorized for Company / Vertical" |
| B3 | CARVSOL_ABAP 02 INFRA | CARVSOL_ABAP | ZBOE_AP | Sirf INFRA LC ki BoE dikhe |
| B4 | CARVSOL_ABAP 02 OTHERS | CARVSOL_ABAP | ZBOE_AP | INFRA wali BoE na dikhe |
| B5 | CARVSOL_ABAP 02 INFRA | CARVSOL_ABAP | Approve | Strategy 02-02 -> agla **99**; mail TO 99 INFRA (na ho to popup) |
| B6 | Strategy BOE 02-03 + ZBOE_REL_LVL mein 03 | CARVSOL_ABAP | Naya BoE approve at 02 | Agla **03** (do checkers) -> phir 99. **Iske liye ZBOE_REL_LVL mein 03 add karna padega** |
| B7 | CARVSOL 99 INFRA | CARVSOL | ZBOE_AP approve | Agla = Site; plant ka site user na ho to **approve block** popup |
| B8 | Site user mapped | site ID | ZBOE_AP list + Post | Sirf apne plant ki BoE; post ke baad mail CC approvers |
| B9 | koi bhi checker | - | Reject | Mail maker ko, CC approvers; SAP inbox wali duplicate mail nahi |
| B10 | ZZBOE_REL wapas lagao (sirf DEV) | - | ZBOE_AP | Parameter ka level chale (test mode) - phir hata do |

---------------------------------------------------------------------------
## C. FLC
Step 4 abhi bana nahi. Same B-table FLC ke liye Step 4 ke baad.

---------------------------------------------------------------------------
## Khule sawal
1. OTHERS (ya kisi aur vertical) ka ek PO - visibility test ke liye (L3-L9, B4).
2. ZBOE_REL_LVL mein level 03 add karein? (B6, do checkers wala test) - ye config data hai.
3. BoE post (B8) 120 mein asli FI document banayega - ok?
4. 99 Finance ke liye kis ID ko kab 99 banayein - plan: CARVSOL ko L10/B7 par.

## Results
(har test ke baad yahan likhenge)

---------------------------------------------------------------------------
## D. Code analysis - har scenario par code kya karega (15.11, local copies = DEV)

### LC (ZICG_PRG_APLC_008)
- User data: LOAD_LC_USER_VERT (F01 ~11274) - ek baar per run. SU3 ZZLC_REL bhara ho (SMD/SMQ) to level wahi + saari Company/Vertical (test mode). Warna ZLC_USR_VERT: level + Company range + Vertical range (blank Company = sab, ALL = sab).
- Table mein user nahi -> ZLCT01 khulte hi "User not maintained in ZLC_USR_VERT" aur band (PBO STATUS_0107). L12 = PASS expected.
- List (PBO ALV_0107): pehle Company + Vertical filter, phir level filter:
  - 01 Maker: apni Company/Vertical ki SAARI LC (sab status).
  - 02/03: sirf status Pending Approval AUR rel_seq = apna level.
  - 95 / 97: sirf apne turn ki.
  - 99: Pending Application / Applied / Live / Complete / Reject.
  - Koi aur level (04, 05...) -> list khaali.
  => L5, L7, L9 code ke hisaab se PASS hone chahiye.
- Company/Vertical check sirf SEND aur APPROVAL par (F01 ~5647). SAVE (draft) par nahi.
- Agla level (OTHER_RELEASE_LEVEL_LC): ZLC_REL_LVL mein current ke baad wala (95/97 skip); agar wo Max se bada -> 99.
  - INFRA 01-02: 01 -> 02 -> 99. OTHERS 01-03: 01 -> 02 -> 03 -> 99. => L6, L8 PASS expected.
- Mail: TO = jis level par LC ab hai (ZLC_USR_VERT, us Vertical/ALL + Company/blank); CC = Min level (maker). Na mile to popup.
- Reject: rel_seq = Min level (maker ke paas).

### BoE (ZLC_BOE_APPROVAL + ZLC_BOE_MAIL_INC + PAI_200)
- Level: ZLC_USR_VERT (SU3 ZZBOE_REL sirf SMD/SMQ). Site flag ZBOE_SITE_USER se.
- List: Maker (01) = apni Company/Vertical ki saari BoE; approver = status 01 + rel_seq = apna level + scope; Site = apne plant.
- Route: ZLC_REL_STRG BOE Min..Max (01 hamesha bahar) + 99 + final(06). 02-02 -> 02, 99, 06.

### GAPS / RISKS mile
| # | Kahan | Kya | Asar | Suggestion |
|---|---|---|---|---|
| G1 | LC create, PO attach | PO ki company (EKKO-BUKRS) = LC ki company check - PO attach wala code local copies mein nahi mila (kisi aur include mein). User keh rahe hain doosri company ka PO lag raha hai | Galat company ka LC ban sakta hai | L0a test se confirm, phir check add (PO attach + SEND par) |
| G2 | LC SAVE | Company/Vertical auth check sirf SEND/APPROVAL par | User doosri Company/Vertical ka DRAFT save kar sakta hai (bhej nahi sakta) | SAVE par bhi same check |
| G3 | LC route | Min_Rel_Seq ko LC "Maker level" maanta hai (CC maker, Reject -> Min). Pehla checker hamesha ZLC_REL_LVL ka next (02) - Min se nahi | Agar LC row mein Min = 02 daala to maker ki jagah 02 ko CC/reject jaayega | LC rows mein Min hamesha 01 rakho; SM30 check mein LC ke liye Min = 01 force karein |
| G4 | LC vs BoE | Min ka matlab alag: LC mein Min = maker (01), BoE mein Min = pehla checker (02) | Config karte waqt confusion | Documentation / SM30 help text |
| G5 | Company x Vertical | Company range aur Vertical range alag-alag | User ki 2 rows (1000/INFRA, 2100/OTHERS) ho to 1000/OTHERS bhi allow | Option 1 mein kam hoga; zarurat ho to pair-wise check |
| G6 | BoE site | User ZLC_USR_VERT mein bhi hai aur ZBOE_SITE_USER mein bhi -> level table wala (jaise 01), Site role nahi milega | 120 mein CARVSOL aur CARVSOL_ABAP dono site users bhi hain -> Site step test ke liye ek ID ko ZLC_USR_VERT se temporarily hatana padega | Real users mein site log alag honge - confirm |
| G7 | BoE levels | ZBOE_REL_LVL mein sirf 01/02/99/06 | LC level 03/95/97 wala user ZBOE_AP khole to error; BoE mein 2 checkers (02-03) possible nahi | 03 add karna ho to ZBOE_REL_LVL data |
| G8 | Checker levels | LC list sirf 02/03 ko checker maanti hai | ZLC_REL_LVL mein 04 jaisa level ho to us user ko list khaali | Abhi sirf 02/03 hain to theek |
| G9 | SU3 | GET PARAMETER SAP memory se; SU3 se hatane ke baad purane session mein value reh sakti hai | Test galat mode mein chalega | SU3 change ke baad logoff/login |

### Test chalane ka order (2 IDs ke saath)
1. Dono IDs: SU3 ZZLC_REL / ZZBOE_REL / ZZFLC_REL hatao -> relogin.
2. LC: L12 -> L0a/L0b -> L1/L2 -> L5 -> L3/L4 -> L6 -> L7/L8 -> L9 -> L10 -> L11.
3. BoE: LC live chahiye (99 -> 95 -> 97 -> 99 bank -> accept). Har step par SM30 se level badlo. Phir B1..B9; Site step (B7/B8) ke liye ek ID ko ZLC_USR_VERT se hatao (G6).

---------------------------------------------------------------------------
## E. Results (15.11.2026, DEV 120)
Setup: CARVSOL SU3 ZZLC_REL/ZZBOE_REL/ZZFLC_REL hataye + relogin. ZLC_USR_VERT: CARVSOL 1000/INFRA/01 (abc@gmail.com), CARVSOL_ABAP 1000/INFRA/02 (checker.infra@test.com; purani galat row CARVSOLABAP delete). ZLC_REL_STRG: BOE/1000/blank 02-02 add; LC/1000/INFRA 01-02 -> 01-03 (03 tak test ke liye). MIRO 5105650604 (PO 4000189334).
| Test | Result | Note |
|---|---|---|
| L0a | GAP confirmed (G1) | Company 1000 LC mein PO 4000188968 (Co 2100) daala -> koi error nahi, LC header ki Company apne aap 2100, Applicant/Consignee 2100 ke. User sirf 1000 ka hai. |
| G2 | confirmed | Usi 2100 LC par SAVE -> "Save this LC as draft?" (auth check nahi). Save SNRO ZCS_LCNUM range 26 / FY2026 missing se ruka, isliye SEND block test nahi hua. |
| L1 | PASS | LC 2026000012 (PO 4000189176, 10,000 INR, INFRA) Save & Send -> "sent for approval", status Pending Checker Approval. |
| L2 | PASS | SOST: "LC : 2026000012 Approval Request" TO checker.infra@test.com, abc@gmail.com (maker CC). |
Note: SEND ke liye mandatory: PO Copy + PI Copy tick + 2 files attach (popup ka Attach Shift+F2), T&C 41A/42C/usance days/credit mode/46A/47A/71B/48.
| L5 (pehli koshish) | Blocked by SU3 | CARVSOL_ABAP ko saari LC dikhi (Live bhi) - USR05 mein CARVSOL_ABAP ZZLC_REL = 01 tha (test mode = maker, sab company/vertical). CARVSOL_ABAP ke paas SU3 auth nahi; CARVSOL se SU01 mein ZZLC_REL hataya ("User CARVSOL_ABAP has changed"). |
| G9 | confirmed | Parameter hatane ke baad bhi usi logon mein ZLCT01 saari LC dikhata raha -> relogin zaroori. |
| L5 | PASS | Relogin ke baad CARVSOL_ABAP (02 INFRA) ko sirf 9 LC, sab "Pending Checker Approval" (02 par), 2026000012 bhi. |
| L6 | PASS | 2026000012 approve at 02 -> "approved - sent to next level"; popup "No mail ID maintained for level 03 / Vertical INFRA" (koi 03 user nahi tha) => route 03 (INFRA 01-03). |
| L6b | PASS | CARVSOL_ABAP SM30 se 03 -> ZLCT01 (relogin nahi chahiye, table naye run mein padhta hai) -> 03 ki list mein 2026000012 + 3 purani -> approve -> popup "No mail ID ... level 99 / INFRA" -> LC 99 par. |
| L10 (list) | PASS | CARVSOL 99 INFRA: 2026000012 "Pending Bank Application" dikha. Vertical filter OTHERS -> khaali. |
| L9 | PASS | CARVSOL ki extra row 1000/ALL/99 -> OTHERS filter par 0010000216 (OTHERS, Closed) dikha => INFRA user ko OTHERS nahi dikhta, ALL ko dikhta hai. Extra row baad mein delete. |
Current data: CARVSOL 1000/INFRA/99, CARVSOL_ABAP 1000/INFRA/03. CARVSOL_ABAP ka SU01 ZZLC_REL (01) bhi hataya. LC 2026000012 = Pending Bank Application (99).

### 15.11 ~11:50 - BG jaisa vertical + FY changes (DEV 110 active, 0 error; TR popup nahi aaya - objects pehle se lock, SE09 check baaki)
- PBO_10 SET_LC_VERTICAL_DROPDOWN: sirf ZLC_USR_VERT verticals (ALL/SU3 test = saare). 120 test: INFRA user ko sirf INFRA - PASS.
- PAI SAVE/SEND/...: Company + Vertical check. 120 test: PO 4000188968 (Co 2100) + Save -> "You are not authorized for Company Code 2100 (ZLC_USR_VERT)" - PASS (G1/G2 fixed).
- PBO ALV_0107: Fiscal Year filter; screen 0107 par ZICG_TA_MMLCAPPL-GJAHR field add (SE80 alphanumeric editor, label "Fiscal Year"). 120: 2025 -> khaali, 2026 -> LC - PASS. Graphical editor setting wapas ON.
- Backup bak_before_vertdd, DEV download dl_1515b.
- Data abhi: CARVSOL 1000/INFRA/01, CARVSOL_ABAP 1000/INFRA/03, INFRA strategy 01-03. CARVSOLABAP row (asli user) maine delete ki thi - zarurat ho to wapas.
- Baaki: L3 vertical SAVE block, L11 reject, 99->95->97->bank->Live, poore BoE tests, Step 4 FLC.
- CARVSOLABAP: user ne bola 120 mein unke paas nahi, ZLC_USR_VERT row wapas NAHI dalni (decision 15.11).

### 15.11 ~22:50 - LC finance chain (CARVSOL level SM30 se badal kar)
| Step | Result | Note |
|---|---|---|
| 99 Save&Send -> 95 | PASS | House bank BONAR chahiye tha. "sent to Finance Checker". Popup "No mail ID level 01/INFRA" (maker CC; us waqt koi 01 user nahi) - expected. |
| 95 list + approve -> 97 | PASS | 95 list mein sirf Pending Finance Checker. "Approve and send to Auditor?" -> popup no mail 97. |
| 97 approve -> 99 | PASS | "Approve and return to Finance?" -> popup no mail 99 (us waqt CARVSOL 97 tha). |
| 99 Sent To Bank | PASS | CC Account No mandatory (test value TESTCC001). "LC 2026000012 sent to bank", status Pending Bank Acceptance / Applied. |
| 99 Accept | PASS | External LC Copy tick + 3rd file attach + Ext LC TESTLC12 + start 16.11.2026 -> "accepted by bank", status LIVE. |
LC 2026000012 ab LIVE - BoE test ke liye use hoga. Data: CARVSOL 1000/INFRA/99, CARVSOL_ABAP 1000/INFRA/95.

### 15.11 ~23:00 - BoE test start (CARVSOL 1000/INFRA/01, CARVSOL_ABAP 1000/INFRA/02)
- ZBOE_AP as maker 01 INFRA: 65 mein se 19 BoE dikhi (scope filter laga) - PASS (aur verify: kya ye 19 sab INFRA LC ki hain - SE16 se baaki).
- BoE create blocked by TEST DATA (code issue nahi):
  - LC 2026000012 (Live): maine 31C LC Start Date 16.11.2026 (future) daali -> "BoE Date cannot be before the LC Date" + aaj ki date future nahi ho sakti. Is LC par aaj BoE nahi ban sakti.
  - LC 0010000241: invoice 3,028,646 > LC balance 117,900 -> "selected total exceeds remaining LC balance".
  - Rejected BoE LC 0010000187 edit: "Due date could not be calculated ... check usance days".
  - PO 4000189334: LC max = PO value 60,650 par MIRO invoice gross 71,567 (18% tax) -> BoE amount LC se zyada hoga.
- Chahiye: ek PO + MIRO jiska invoice amount <= LC amount (jaise 0% tax ya chhota partial MIRO), phir LC Live (start date <= aaj), phir BoE.
- 15.11 23:07 Chhota MIRO try: PO 4000189176 item qty 1 (3,093,612), amount 50,000 + tax 18,051 = 68,051, balance 0, simulate OK (30.4L price diff material par), lekin post par 'Invoice document still contains messages' loop (MIGO 5000619868 attachment warning), message log nahi khula. MIRO POST NAHI hua, chhod diya. Chahiye: PO jisme GR qty > 1 ho (partial qty MIRO) ya user khud MIRO kare.

### 15.11 ~23:40 - BoE end-to-end (naya test data)
Data: PO 4500000158 (NB, vendor 10006803, Pipe 40 NO @1,213, plant 1209; release strategy nahi lagti), GR 5000620199 (40 NO, SLoc 0001), MIRO 5105650605 (10 NO, 12,130 + tax 2,183.40 = 14,313.40), LC 2026000013 (INFRA, 48,520, start 15.11.2026) maker->02->03->99->95->97->bank->LIVE (sab PASS).
| Test | Result | Note |
|---|---|---|
| B1 create+submit (maker 01 INFRA) | PASS | ZICG_APLC_T06 LC 2026000013, invoice 14,301.27 -> attachment popup -> "BoE Request 9 submitted and pending approval". Mail "BoE Req 9 ... Approval" TO checker.infra@test.com (route ka pehla level 02) CC abc@gmail.com (maker). |
| B3 checker list (CARVSOL 02) | PASS | ZBOE_AP sirf Req 9, Pending with CHECKER. |
| B5 approve 02 -> 99 | PASS | Strategy BOE 02-02: "No mail ID maintained for level 99 / INFRA" popup (us waqt koi 99 nahi) -> "Request approved and moved to the next level". Mail 'Pending' CC maker. |
| B7 99 approve -> Site | PASS | 99 list mein Req 9 (Pending FINANCE); approve -> next level SITE (plant 1209 site users mapped, block nahi). Mail TO site users abc@gmail.com + checker.infra@test.com. |
| B8 site list | PASS | CARVSOL ki ZLC_USR_VERT row hata kar (G6) -> ZBOE_AP site mode: Req 9 + Req 6 (plant 1209/Malanjkhand), Reject/Post buttons. |
| B9 reject (site) | PASS | Reason TEST REJECT -> "The request has been rejected". Mail TO maker CARVSOL SU01 email (a.kadir1@...) - ZLC_USR_VERT row nahi thi to SU01 fallback chala. |
| Maker list scope | PASS (pehle) | Maker ko 65 mein se 19 BoE. |
| Post (B8 post) | NOT DONE | FI posting create karta - user se poochna. |
| Site block (koi site user nahi) | NOT DONE | Plant bina ZBOE_SITE_USER ke chahiye. |
G6 confirmed in practice: site role ke liye user ko ZLC_USR_VERT se hatana pada. CARVSOL row wapas 1000/INFRA/01 daal di. CARVSOL_ABAP 1000/INFRA/02.
| Resubmit (rejected Req 9) | PASS | Maker Edit -> Submit -> "BoE Request 9 has been resubmitted". Mail 'Resub...' TO checker.infra (02) CC abc (maker). |
| 02 -> 99 -> Site (2nd round) | PASS | same as before. |
| B8 Post (site) | PASS | CARVSOL ki ZLC_USR_VERT row hata kar site mode -> Post -> "BoE posted. Document 1500000269" (FI doc 120). Mail 'BoE Req 9 ... Posted' TO maker (SU01 a.kadir1@...); approvers bhi CARVSOL the to dedup. |
Data restore: CARVSOL 1000/INFRA/01 (abc@gmail.com) wapas, CARVSOL_ABAP 1000/INFRA/02.
Baaki: site block (plant bina site user), L3 vertical SAVE block, G3 fix (110), Step 4 FLC.

### 16.11 - G3 fix + FLC Step 4 (110 active, 0 error; 120 test)
| Test | Result | Note |
|---|---|---|
| G3: LC row Min = 02 | PASS | SM30 ZLC_REL_STRG save -> "For LC, Min Release Seq must be 01 (Maker)" |
| G3: BOE row Min = 01 | PASS | "For BOE/FLC, Min must be a Checker level (not 01)". Data wapas: BOE 02-02, LC INFRA 01-03, "Data was saved". |
| FLC maker list (CARVSOL 01) | PASS | Maker ko apne scope ki requests dikhti hain. |
| FLC checker role from table (CARVSOL -> 02 via SM30, bina SU3) | PASS | Sirf 5 "Pending Checker" requests (LC 0010000105/112/137), Pending With = CHECKER. |
| FLC checker scope | PASS | SE16 ZICG_TA_MMLCAPPL: LC 105-137 sab 1000/INFRA = user ka scope. |
| FLC full create -> approve -> finance -> site post | NOT DONE | Live FRGN (foreign currency) INFRA LC chahiye; abhi nahi hai. |
Data restore: CARVSOL 1000/INFRA/01 wapas (SM30 "Data was saved").
FLC test data (16.11): template = posted FLC Req 33 -> PO 4100000199 (ZIMP, vendor 10019374 Yokohama, USD) -> PR 1000175992 (ZS2H).
Naya PR 1000176039 (ZS2H, matl 1700016296, 30 NO, plant 1209, deliv 17.11.2026) -> released (N7: L1,T7,G2,C1,L7).
Naya PO 4100000208 (ZIMP, 10 NO @ 6,420 USD, V0, DP 100% 64,200 USD due 17.11.2026) -> released (I4: L1,L2,C1,L3,L4,DS). PR mein 20 NO baaki -> aur POs ban sakte hain.

### 16.11 ~09:12-09:32 - FRGN LC + FLC end-to-end (120)
| Step | Result | Note |
|---|---|---|
| LC create (01) | PASS | LC 2026000014 FRGN/INFRA, PO 4100000208, USD 64,200. Vertical dropdown mein sirf INFRA. Save & Send (Shift+F2) -> Pending Checker. |
| 02 -> 03 -> 99 -> 95 -> 97 -> 99 bank -> Accept | PASS | 99: BONAR + CC TESTCC014. Accept: Ext LC EXTFLC14, start 16.11.2026, 3rd file. LIVE. "No mail ID" popups 03/99/95/97/01 = expected (koi user nahi). |
| FLC create (maker 01) | PASS | Req 38, bill BILL1611, rate 88.70, INR 5,694,540; attachment mandatory ("At least one attachment is required"). "submitted for Checker approval". |
| FLC checker (02 from table) | PASS | Req 38 checker list mein; approve -> "sent to Finance". Popup "No mail ID level 99 / INFRA" = naya ZLC_USR_VERT mail logic. |
| FLC finance (99) | PASS | Finance list mein Req 38 (+17); approve -> "sent to the site for posting" (plant 1209 site user hai). |
| FLC site post | PASS | CARVSOL row ZLC_USR_VERT se hata kar (G6) site list -> Post -> "Request 38 posted. Liability 1900000920, Acceptance Debit 1500000270". |
Data restore: CARVSOL 1000/INFRA/01 TEST MAKER abc@gmail.com wapas add; CARVSOL_ABAP 1000/INFRA/02.

### 16.11 ~09:45 - baaki items
| Test | Result | Note |
|---|---|---|
| L3 vertical block | PASS | ZLCT01 create: Vertical dropdown mein sirf user ka INFRA (OTHERS select hi nahi ho sakta). SAVE/SEND check code mein bhi (company check 2100 se pehle PASS). |
| FLC site block | PASS | ZBOE_SITE_USER se 1209 rows temp hataye, CARVSOL 99, Req 17 approve -> "No site user is mapped for plant ... Request not approved". Req 17 Finance par hi raha. Rows wapas (7 rows), CARVSOL 01. |
| BoE site block | PASS (09:57) | Req 6 (LC 187, plant 1209, site par tha) -> site se reject "SITE BLOCK TEST" -> maker resubmit -> 02 approve -> 1209 site rows temp hataye -> 99 approve -> "No site user is mapped for plant 1209 in ZBOE_SITE_USER. Request not approved" + Req 6 Finance par hi raha. Restore: site rows wapas (7), Req 6 ko 99 se approve -> wapas SITE (pehle jaisa), CARVSOL 01. |
| SE09 TR | ISSUE | SMDK916729 (task SMDK916730, 66 obj): BoE/ZBOE_*/ZLC_USR_VERT/ZLC_PROCESS/ZLC_BOE_MAIL_INC etc. LEKIN ZICG_PRG_APLC_008* (LC program, includes, screen 0107), ZLC_REL_STRG, ZLC_REL_LVL -> SMDK916635 (task 916636) "Carvsol : FI : CR : ZLC"; ZICG_PRG_APLC_FLCACPT* -> SMDK916798 (task 916799) "CSIPL: Gufran: 04.09.2026: FLC". Teeno TR saath move karne honge. |
Baaki: BoE site block, L3, SE09 TR SMDK916729 check (user release karega).

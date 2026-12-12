# LC / BoE / FLC - Old handover vs current SAP code

Old code = handover zip (16.11.2026). New code = downloaded from SAP DEV 120 on 12.12.2026 (SE38, display only).

| Object | Status |
|---|---|
| ZICG_PRG_APLC_008 (LC) - TOP, PBO, F01 | Changed |
| ZICG_PRG_APLC_008 - PAI, PBO_10, PBO_101, PBO_102, PBO_103, PAI_102 | Same as old |
| ZICG_PRG_APLC_008 - PBO_200, PAI_10, PBO_104, PAI_101, PAI_104, PAI_106, CLASS | Not in old handover, downloaded now |
| ZLC_BOE_APPROVAL (BoE list / approval) | Changed a lot (2368 -> 3765 lines) |
| ZLC_BOE_MAIL_INC (BoE mail + Office Note) | Changed a lot (1000 -> 1982 lines) |
| ZICG_INC_APLC_005_PAI_200 (BoE create) | Changed (1555 -> 1998 lines) |
| ZICG_PRG_APLC_FLCACPT_F01 (FLC) | Same as old |
| ZICG_RPT_LC_REQ | Same as old |
| LZLC_REL_STRGF01, LZLC_USR_VERTF01 (SM30 checks) | Same as old |

## LC (ZICG_PRG_APLC_008)

1. LC lock: if one user has the LC open in change / approve, another user gets it in Display only (LOCK_LC / UNLOCK_LC, same as BG).
2. Screen 107 title now shows the user's role, e.g. "LC Request - Checker 1" (GET_LC_ROLE_TEXT).
3. All missing mandatory fields come together in one popup list before Save / Send (COLLECT_LC_MISSING_FIELDS, SHOW_LC_MISSING_POPUP).

## BoE create (ZICG_INC_APLC_005_PAI_200), 28.11 - 07.12.2026

1. Save Draft (status 00): no mail and no route. BoE No. and Date can be blank in a draft.
2. Due On date can be edited, but it cannot be before the BoE Date.
3. New "Calculation of Bill of Exchange" popup: Invoice - TDS, + interest + GST - TDS on interest, - excess material = calculated BoE. The user can enter the accepted (vendor) amount.
4. LC balance check now uses the accepted amount of each BoE.
5. BoE without Debit Note (D18): the maker confirms, then the checker has to approve without DN.

## BoE approval (ZLC_BOE_APPROVAL)

1. The list is now like ZLCT01: a filter block on screen 500 on top and an OO ALV below. Selection screen 1100 is commented out.
2. Toolbar buttons depend on the role. The Maker gets Delete Draft.
3. New columns: Vertical, Accepted Amount, DN status.
4. Office Note and BoE Slip buttons inside the request view.
5. Checker can "approve without DN" with a reason (ASK_DN_WAIVER).
6. Link DN (Site only): link a late Debit Note to a posted BoE (LINK_LATE_DN, history 'DN').

## BoE mail / Office Note (ZLC_BOE_MAIL_INC)

1. New Office Note PDF (ZBN_* forms), as per the client's Acceptance format from the 28.11 meeting.
2. Mail body uses the maker's saved calculation, the excess material line, accepted vs calculated difference, and the no-DN case.

## Not downloaded (check in SAP if needed)

- Screens / GUI status of ZLC_BOE_APPROVAL (screen 300, 500) and new table fields in ZLC_BOE_REQ (calc fields, BOE_ACC, DN_STAT). These are SE51 / SE11 objects, not source code.
- FLC TOP / main include (only F01 was in the old handover).

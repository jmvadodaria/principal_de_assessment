# How many rows were read, kept, repeated, or set aside, and why:

## transactions:
    - read: 42
    - kept: 36
    - exact_duplicates: 1 pair
    - updated_versions: 1 pair
    - set_aside_for_review: 4
    - reasons_for_quarantine: INVALID_AMOUNT, MISSING_MERCHANT_ID, INVALID_TRX_TYPE, INVALID_MERCHANT_ON_REFUND_TRX

## merchants:
    - read: 9
    - kept: 9
    - set_aside_for_review: 0

## screening_results:
    - read: 10
    - kept: 9
    - set_aside_for_review: 1
    - reason_for_quarantine: UNKNOWN_MERCHANT

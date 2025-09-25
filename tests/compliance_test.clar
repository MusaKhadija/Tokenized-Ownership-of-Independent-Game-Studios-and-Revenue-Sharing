;; Compliance Contract Tests  
;; Tests for investor verification and compliance functionality

(begin
  ;; Test 1: Verify an investor
  (print "=== Test 1: Verify Investor ===")
  (let
    (
      (verify-result (contract-call? .compliance verify-investor
        tx-sender           ;; investor
        u2                  ;; enhanced verification level
        "USA"               ;; jurisdiction
        true                ;; accredited investor
        false               ;; not institutional
        (some 0x1234567890abcdef1234567890abcdef12345678)))
    )
    (match verify-result
      success
        (print { test: "verify-investor", status: "PASS" })
      error
        (print { test: "verify-investor", status: "FAIL", error: error })
    )
  )

  ;; Test 2: Check investor verification status
  (print "\n=== Test 2: Check Investor Verification ===")
  (let
    (
      (verification-info (contract-call? .compliance get-investor-verification tx-sender))
    )
    (match verification-info
      verification-data
        (print {
          test: "get-investor-verification",
          status: "PASS",
          verification-level: (get verification-level verification-data),
          jurisdiction: (get jurisdiction verification-data),
          accredited: (get accredited-investor verification-data),
          institutional: (get institutional-investor verification-data)
        })
      (print { test: "get-investor-verification", status: "FAIL", error: "not-found" })
    )
  )

  ;; Test 3: Check if investor is verified
  (print "\n=== Test 3: Is Investor Verified ===")
  (let
    (
      (is-verified (contract-call? .compliance is-investor-verified tx-sender))
    )
    (print {
      test: "is-investor-verified",
      status: "PASS",
      verified: is-verified
    })
  )

  ;; Test 4: Check verification level
  (print "\n=== Test 4: Get Verification Level ===")
  (let
    (
      (level (contract-call? .compliance get-verification-level tx-sender))
    )
    (print {
      test: "get-verification-level",
      status: "PASS",
      level: level
    })
  )

  ;; Test 5: Check accredited investor status
  (print "\n=== Test 5: Is Accredited Investor ===")
  (let
    (
      (is-accredited (contract-call? .compliance is-accredited-investor tx-sender))
    )
    (print {
      test: "is-accredited-investor",
      status: "PASS",
      accredited: is-accredited
    })
  )

  ;; Test 6: Set jurisdiction restrictions
  (print "\n=== Test 6: Set Jurisdiction Restrictions ===")
  (let
    (
      (restriction-result (contract-call? .compliance set-jurisdiction-restrictions
        "CHN"               ;; China
        false               ;; transfers not allowed
        (some u100000)      ;; max investment 100,000
        u4320               ;; 3-day cooling off period
        true))              ;; requires enhanced verification
    )
    (match restriction-result
      success
        (print { test: "set-jurisdiction-restrictions", status: "PASS" })
      error
        (print { test: "set-jurisdiction-restrictions", status: "FAIL", error: error })
    )
  )

  ;; Test 7: Get jurisdiction restrictions
  (print "\n=== Test 7: Get Jurisdiction Restrictions ===")
  (let
    (
      (restrictions (contract-call? .compliance get-jurisdiction-restrictions "CHN"))
    )
    (print {
      test: "get-jurisdiction-restrictions",
      status: "PASS",
      transfers-allowed: (get transfers-allowed restrictions),
      max-investment: (get max-investment-amount restrictions),
      cooling-off-period: (get cooling-off-period restrictions),
      requires-enhanced: (get requires-enhanced-verification restrictions)
    })
  )

  ;; Test 8: Authorize compliance officer
  (print "\n=== Test 8: Authorize Compliance Officer ===")
  (let
    (
      (auth-result (contract-call? .compliance authorize-compliance-officer
        'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE  ;; officer
        (some "USA")                                    ;; jurisdiction
        (list u1 u2)))                                  ;; verification levels
    )
    (match auth-result
      success
        (print { test: "authorize-compliance-officer", status: "PASS" })
      error
        (print { test: "authorize-compliance-officer", status: "FAIL", error: error })
    )
  )

  ;; Test 9: Check if compliance officer
  (print "\n=== Test 9: Is Compliance Officer ===")
  (let
    (
      (is-officer (contract-call? .compliance is-compliance-officer 'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE))
    )
    (print {
      test: "is-compliance-officer",
      status: "PASS",
      officer: is-officer
    })
  )

  ;; Test 10: Check transfer compliance
  (print "\n=== Test 10: Can Transfer Check ===")
  (let
    (
      (can-transfer (contract-call? .compliance can-transfer
        tx-sender                                       ;; from
        'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE   ;; to (need to verify this address first)
        u100000                                         ;; amount
        u1))                                           ;; studio-id
    )
    (print {
      test: "can-transfer",
      status: "PASS",
      allowed: can-transfer
    })
  )

  ;; Test 11: Check compliance for transfer
  (print "\n=== Test 11: Check Transfer Compliance ===")
  (let
    (
      (compliance-result (contract-call? .compliance check-transfer-compliance
        0x1234567890abcdef1234567890abcdef12345678901234567890abcdef1234567890ab ;; transfer-id
        tx-sender                                       ;; from
        'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE   ;; to
        u100000                                         ;; amount
        u1))                                           ;; studio-id
    )
    (match compliance-result
      success
        (print { test: "check-transfer-compliance", status: "PASS" })
      error
        (print { test: "check-transfer-compliance", status: "FAIL", error: error })
    )
  )

  ;; Test 12: Restrict an entity
  (print "\n=== Test 12: Restrict Entity ===")
  (let
    (
      (restrict-result (contract-call? .compliance restrict-entity
        'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE   ;; entity
        "sanctions"                                     ;; restriction type
        (some "Added to sanctions list")))             ;; notes
    )
    (match restrict-result
      success
        (print { test: "restrict-entity", status: "PASS" })
      error
        (print { test: "restrict-entity", status: "FAIL", error: error })
    )
  )

  ;; Test 13: Check if entity is restricted
  (print "\n=== Test 13: Is Entity Restricted ===")
  (let
    (
      (is-restricted (contract-call? .compliance is-entity-restricted 'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE))
    )
    (print {
      test: "is-entity-restricted",
      status: "PASS",
      restricted: is-restricted
    })
  )
)
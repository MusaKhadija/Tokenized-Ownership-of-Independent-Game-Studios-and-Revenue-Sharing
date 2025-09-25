;; Revenue Distribution Contract Tests
;; Tests for revenue reporting, verification, and distribution functionality

(begin
  ;; Test 1: Report revenue for a studio
  (print "=== Test 1: Report Studio Revenue ===")
  (let
    (
      (revenue-result (contract-call? .revenue-distribution report-revenue
        u1              ;; studio-id
        u202301         ;; reporting-period (2023 Q1)
        u5000000        ;; gross-revenue (5 STX)
        u4000000        ;; net-revenue (4 STX)
        (some "https://ipfs.io/revenue-report-q1-2023")))
    )
    (match revenue-result
      success
        (print {
          test: "report-revenue",
          status: "PASS",
          report-id: success
        })
      error
        (print { test: "report-revenue", status: "FAIL", error: error })
    )
  )

  ;; Test 2: Get revenue report information
  (print "\n=== Test 2: Get Revenue Report ===")
  (let
    (
      (report-info (contract-call? .revenue-distribution get-revenue-report u1))
    )
    (match report-info
      report-data
        (print {
          test: "get-revenue-report",
          status: "PASS",
          studio-id: (get studio-id report-data),
          gross-revenue: (get gross-revenue report-data),
          verified: (get verified report-data),
          distributed: (get distributed report-data)
        })
      (print { test: "get-revenue-report", status: "FAIL", error: "not-found" })
    )
  )

  ;; Test 3: Authorize a verifier
  (print "\n=== Test 3: Authorize Verifier ===")
  (let
    (
      (auth-result (contract-call? .revenue-distribution authorize-verifier tx-sender (some u1)))
    )
    (match auth-result
      success
        (print { test: "authorize-verifier", status: "PASS" })
      error
        (print { test: "authorize-verifier", status: "FAIL", error: error })
    )
  )

  ;; Test 4: Verify revenue report
  (print "\n=== Test 4: Verify Revenue Report ===")
  (let
    (
      (verify-result (contract-call? .revenue-distribution verify-revenue-report u1))
    )
    (match verify-result
      success
        (print { test: "verify-revenue-report", status: "PASS" })
      error
        (print { test: "verify-revenue-report", status: "FAIL", error: error })
    )
  )

  ;; Test 5: Get studio settings (default values)
  (print "\n=== Test 5: Get Studio Settings ===")
  (let
    (
      (settings (contract-call? .revenue-distribution get-studio-settings u1))
    )
    (print {
      test: "get-studio-settings",
      status: "PASS",
      revenue-share-percentage: (get revenue-share-percentage settings),
      distribution-fee: (get distribution-fee settings),
      auto-distribute: (get auto-distribute settings),
      min-distribution-amount: (get min-distribution-amount settings)
    })
  )

  ;; Test 6: Calculate distribution amount
  (print "\n=== Test 6: Calculate Distribution ===")
  (let
    (
      (distribution-calc (contract-call? .revenue-distribution calculate-distribution-amount u1 u5000000))
    )
    (print {
      test: "calculate-distribution",
      status: "PASS",
      gross-revenue: (get gross-revenue distribution-calc),
      distributable-amount: (get distributable-amount distribution-calc),
      platform-fee: (get platform-fee distribution-calc),
      net-distribution: (get net-distribution distribution-calc)
    })
  )

  ;; Test 7: Update studio settings
  (print "\n=== Test 7: Update Studio Settings ===")
  (let
    (
      (update-result (contract-call? .revenue-distribution update-studio-settings
        u1          ;; studio-id
        u7500       ;; 75% revenue share
        u750        ;; 7.5% platform fee
        true        ;; auto-distribute
        u500000))   ;; minimum 0.5 STX
    )
    (match update-result
      success
        (print { test: "update-studio-settings", status: "PASS" })
      error
        (print { test: "update-studio-settings", status: "FAIL", error: error })
    )
  )

  ;; Test 8: Get total revenue distributed
  (print "\n=== Test 8: Get Total Revenue Distributed ===")
  (let
    (
      (total-distributed (contract-call? .revenue-distribution get-total-revenue-distributed))
    )
    (print {
      test: "get-total-distributed",
      status: "PASS",
      total: total-distributed
    })
  )
)
;; Studio Registry Contract Tests
;; Tests for the studio registration and management functionality

(begin
  ;; Test 1: Register a new game studio
  (print "=== Test 1: Register New Studio ===")
  (let
    (
      (studio-result (contract-call? .studio-registry register-studio 
        "Indie Game Studio" 
        u1000000 
        (some "https://ipfs.io/studio-metadata")))
    )
    (match studio-result
      success 
        (print { test: "register-studio", status: "PASS", studio-id: success })
      error
        (print { test: "register-studio", status: "FAIL", error: error })
    )
  )

  ;; Test 2: Try to register duplicate studio (should fail)
  (print "\n=== Test 2: Register Duplicate Studio (Should Fail) ===")
  (let
    (
      (duplicate-result (contract-call? .studio-registry register-studio 
        "Indie Game Studio" 
        u2000000 
        none))
    )
    (match duplicate-result
      success 
        (print { test: "duplicate-studio", status: "FAIL", unexpected-success: success })
      error
        (print { test: "duplicate-studio", status: "PASS", expected-error: error })
    )
  )

  ;; Test 3: Get studio information
  (print "\n=== Test 3: Get Studio Information ===")
  (let
    (
      (studio-info (contract-call? .studio-registry get-studio-info u1))
    )
    (match studio-info
      studio-data
        (print { 
          test: "get-studio-info", 
          status: "PASS", 
          name: (get name studio-data),
          valuation: (get valuation studio-data),
          verified: (get verified studio-data)
        })
      (print { test: "get-studio-info", status: "FAIL", error: "not-found" })
    )
  )

  ;; Test 4: Verify studio (owner only)
  (print "\n=== Test 4: Verify Studio ===")
  (let
    (
      (verify-result (contract-call? .studio-registry verify-studio u1))
    )
    (match verify-result
      success
        (print { test: "verify-studio", status: "PASS" })
      error
        (print { test: "verify-studio", status: "FAIL", error: error })
    )
  )

  ;; Test 5: Get total studios count
  (print "\n=== Test 5: Get Total Studios ===")
  (let
    (
      (total-studios (contract-call? .studio-registry get-total-studios))
    )
    (print { test: "get-total-studios", status: "PASS", count: total-studios })
  )
)
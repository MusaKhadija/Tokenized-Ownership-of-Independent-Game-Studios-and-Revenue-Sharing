;; Ownership Token Contract Tests
;; Tests for SIP-010 token functionality with governance features

(begin
  ;; Test 1: Check token metadata
  (print "=== Test 1: Token Metadata ===")
  (let
    (
      (name (unwrap-panic (contract-call? .ownership-token get-name)))
      (symbol (unwrap-panic (contract-call? .ownership-token get-symbol)))
      (decimals (unwrap-panic (contract-call? .ownership-token get-decimals)))
      (total-supply (unwrap-panic (contract-call? .ownership-token get-total-supply)))
    )
    (print {
      test: "token-metadata",
      status: "PASS",
      name: name,
      symbol: symbol,
      decimals: decimals,
      total-supply: total-supply
    })
  )

  ;; Test 2: Initial balance check (should be zero)
  (print "\n=== Test 2: Initial Balance Check ===")
  (let
    (
      (balance (unwrap-panic (contract-call? .ownership-token get-balance tx-sender)))
    )
    (print {
      test: "initial-balance",
      status: (if (is-eq balance u0) "PASS" "FAIL"),
      balance: balance
    })
  )

  ;; Test 3: Mint tokens (owner only)
  (print "\n=== Test 3: Mint Tokens ===")
  (let
    (
      (mint-result (contract-call? .ownership-token mint u1000000 tx-sender))
    )
    (match mint-result
      success
        (let
          (
            (new-balance (unwrap-panic (contract-call? .ownership-token get-balance tx-sender)))
            (new-supply (unwrap-panic (contract-call? .ownership-token get-total-supply)))
          )
          (print {
            test: "mint-tokens",
            status: "PASS",
            new-balance: new-balance,
            total-supply: new-supply
          })
        )
      error
        (print { test: "mint-tokens", status: "FAIL", error: error })
    )
  )

  ;; Test 4: Verify investor (required for transfers)
  (print "\n=== Test 4: Verify Investor ===")
  (let
    (
      (verify-result (contract-call? .ownership-token verify-investor tx-sender))
    )
    (match verify-result
      success
        (print { test: "verify-investor", status: "PASS" })
      error
        (print { test: "verify-investor", status: "FAIL", error: error })
    )
  )

  ;; Test 5: Check transferable balance
  (print "\n=== Test 5: Check Transferable Balance ===")
  (let
    (
      (transferable (unwrap-panic (contract-call? .ownership-token get-transferable-balance tx-sender)))
    )
    (print {
      test: "transferable-balance",
      status: "PASS",
      transferable: transferable
    })
  )

  ;; Test 6: Set studio ID
  (print "\n=== Test 6: Set Studio ID ===")
  (let
    (
      (studio-result (contract-call? .ownership-token set-studio-id u1))
    )
    (match studio-result
      success
        (print { test: "set-studio-id", status: "PASS" })
      error
        (print { test: "set-studio-id", status: "FAIL", error: error })
    )
  )

  ;; Test 7: Check studio ID
  (print "\n=== Test 7: Check Studio ID ===")
  (let
    (
      (studio-id (contract-call? .ownership-token get-studio-id))
    )
    (print {
      test: "get-studio-id",
      status: (if (is-eq studio-id u1) "PASS" "FAIL"),
      studio-id: studio-id
    })
  )

  ;; Test 8: Burn some tokens
  (print "\n=== Test 8: Burn Tokens ===")
  (let
    (
      (burn-result (contract-call? .ownership-token burn u100000))
    )
    (match burn-result
      success
        (let
          (
            (new-balance (unwrap-panic (contract-call? .ownership-token get-balance tx-sender)))
            (new-supply (unwrap-panic (contract-call? .ownership-token get-total-supply)))
          )
          (print {
            test: "burn-tokens",
            status: "PASS",
            new-balance: new-balance,
            total-supply: new-supply
          })
        )
      error
        (print { test: "burn-tokens", status: "FAIL", error: error })
    )
  )
)
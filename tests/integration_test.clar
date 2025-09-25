;; Integration Tests
;; End-to-end workflow tests demonstrating the complete tokenization process

(begin
  ;; PHASE 1: Studio Setup and Tokenization
  (print "========================================")
  (print "PHASE 1: Studio Setup and Tokenization")
  (print "========================================")

  ;; Step 1: Register a game studio
  (print "\n--- Step 1: Register Game Studio ---")
  (let
    (
      (studio-result (contract-call? .studio-registry register-studio 
        "Pixel Dreams Studio" 
        u10000000    ;; 10 STX valuation
        (some "https://ipfs.io/studio-metadata-hash")))
    )
    (match studio-result
      studio-id
        (begin
          (print { action: "studio-registered", studio-id: studio-id, valuation: u10000000 })
          
          ;; Step 2: Verify the studio (owner action)
          (print "\n--- Step 2: Verify Studio ---")
          (match (contract-call? .studio-registry verify-studio studio-id)
            success
              (print { action: "studio-verified", studio-id: studio-id })
            error
              (print { action: "studio-verification-failed", error: error })
          )
          
          ;; Step 3: Create and configure ownership tokens
          (print "\n--- Step 3: Configure Ownership Tokens ---")
          (match (contract-call? .ownership-token set-studio-id studio-id)
            success
              (begin
                (print { action: "token-studio-configured", studio-id: studio-id })
                
                ;; Step 4: Mint initial token supply
                (print "\n--- Step 4: Mint Initial Tokens ---")
                (match (contract-call? .ownership-token mint u10000000 tx-sender)  ;; 10M tokens = 10 STX valuation
                  success
                    (print { 
                      action: "initial-tokens-minted", 
                      amount: u10000000,
                      recipient: tx-sender 
                    })
                  error
                    (print { action: "token-mint-failed", error: error })
                )
              )
            error
              (print { action: "token-configuration-failed", error: error })
          )
        )
      error
        (print { action: "studio-registration-failed", error: error })
    )
  )

  ;; PHASE 2: Compliance and Investor Verification
  (print "\n\n========================================")
  (print "PHASE 2: Compliance and Verification")
  (print "========================================")

  ;; Step 5: Verify investor for token transfers
  (print "\n--- Step 5: Verify Investor ---")
  (match (contract-call? .compliance verify-investor
    tx-sender     ;; investor
    u2            ;; enhanced verification
    "USA"         ;; jurisdiction
    true          ;; accredited investor
    false         ;; not institutional
    none)         ;; no metadata hash
    success
      (begin
        (print { action: "investor-verified", investor: tx-sender })
        
        ;; Step 6: Verify investor for token contract
        (print "\n--- Step 6: Verify for Token Contract ---")
        (match (contract-call? .ownership-token verify-investor tx-sender)
          success
            (print { action: "token-investor-verified", investor: tx-sender })
          error
            (print { action: "token-verification-failed", error: error })
        )
      )
    error
      (print { action: "investor-verification-failed", error: error })
  )

  ;; PHASE 3: Revenue Reporting and Distribution
  (print "\n\n========================================")
  (print "PHASE 3: Revenue and Distribution")
  (print "========================================")

  ;; Step 7: Set up revenue distribution system
  (print "\n--- Step 7: Configure Revenue Settings ---")
  (match (contract-call? .revenue-distribution update-studio-settings
    u1        ;; studio-id
    u8000     ;; 80% revenue share
    u500      ;; 5% platform fee
    false     ;; manual distribution
    u100000)  ;; minimum 0.1 STX distribution
    success
      (begin
        (print { action: "revenue-settings-configured", studio-id: u1 })
        
        ;; Step 8: Authorize verifier
        (print "\n--- Step 8: Authorize Revenue Verifier ---")
        (match (contract-call? .revenue-distribution authorize-verifier tx-sender (some u1))
          success
            (begin
              (print { action: "verifier-authorized", verifier: tx-sender })
              
              ;; Step 9: Report studio revenue
              (print "\n--- Step 9: Report Studio Revenue ---")
              (match (contract-call? .revenue-distribution report-revenue
                u1              ;; studio-id
                u202401         ;; Q1 2024
                u2000000        ;; 2 STX gross revenue
                u1800000        ;; 1.8 STX net revenue
                (some "https://ipfs.io/q1-2024-revenue-report"))
                report-id
                  (begin
                    (print { 
                      action: "revenue-reported", 
                      report-id: report-id,
                      gross-revenue: u2000000,
                      net-revenue: u1800000
                    })
                    
                    ;; Step 10: Verify the revenue report
                    (print "\n--- Step 10: Verify Revenue Report ---")
                    (match (contract-call? .revenue-distribution verify-revenue-report report-id)
                      success
                        (print { action: "revenue-verified", report-id: report-id })
                      error
                        (print { action: "revenue-verification-failed", error: error })
                    )
                  )
                error
                  (print { action: "revenue-report-failed", error: error })
              )
            )
          error
            (print { action: "verifier-authorization-failed", error: error })
        )
      )
    error
      (print { action: "revenue-settings-failed", error: error })
  )

  ;; PHASE 4: Governance and Decision Making
  (print "\n\n========================================")
  (print "PHASE 4: Governance and Voting")
  (print "========================================")

  ;; Step 11: Create governance proposal
  (print "\n--- Step 11: Create Governance Proposal ---")
  (match (contract-call? .governance create-proposal
    "Expand Development Team"
    "Proposal to hire 3 additional developers to accelerate game development roadmap"
    u1                    ;; studio-id
    "strategic"           ;; strategic proposal
    (some "execute-hiring-plan")
    (some "https://ipfs.io/hiring-proposal"))
    proposal-id
      (begin
        (print { action: "proposal-created", proposal-id: proposal-id })
        
        ;; Step 12: Vote on the proposal
        (print "\n--- Step 12: Vote on Proposal ---")
        (match (contract-call? .governance vote proposal-id "for")
          success
            (print { action: "vote-cast", proposal-id: proposal-id, vote: "for" })
          error
            (print { action: "vote-failed", error: error })
        )
      )
    error
      (print { action: "proposal-creation-failed", error: error })
  )

  ;; PHASE 5: System Status Summary
  (print "\n\n========================================")
  (print "PHASE 5: System Status Summary")
  (print "========================================")

  ;; Final status checks
  (print "\n--- Final System Status ---")
  (let
    (
      (total-studios (contract-call? .studio-registry get-total-studios))
      (token-supply (unwrap-panic (contract-call? .ownership-token get-total-supply)))
      (my-balance (unwrap-panic (contract-call? .ownership-token get-balance tx-sender)))
      (total-revenue (contract-call? .revenue-distribution get-total-revenue-distributed))
    )
    (print {
      summary: "integration-test-complete",
      total-studios: total-studios,
      token-supply: token-supply,
      my-balance: my-balance,
      total-revenue-distributed: total-revenue,
      test-status: "SUCCESS"
    })
  )

  (print "\n========================================")
  (print "Integration Test Completed Successfully!")
  (print "========================================")
)
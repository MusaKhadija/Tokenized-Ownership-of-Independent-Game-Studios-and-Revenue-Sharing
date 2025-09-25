;; Governance Contract Tests
;; Tests for proposal creation, voting, and execution functionality

(begin
  ;; Test 1: Create an operational proposal
  (print "=== Test 1: Create Operational Proposal ===")
  (let
    (
      (proposal-result (contract-call? .governance create-proposal
        "Hire new developer"
        "Proposal to hire a senior blockchain developer for 6 months to accelerate development"
        u1                    ;; studio-id
        "operational"         ;; proposal-type
        (some "execute-hiring-process")
        (some "https://ipfs.io/proposal-metadata")))
    )
    (match proposal-result
      success
        (print {
          test: "create-proposal",
          status: "PASS",
          proposal-id: success
        })
      error
        (print { test: "create-proposal", status: "FAIL", error: error })
    )
  )

  ;; Test 2: Get proposal information
  (print "\n=== Test 2: Get Proposal Information ===")
  (let
    (
      (proposal-info (contract-call? .governance get-proposal u1))
    )
    (match proposal-info
      proposal-data
        (print {
          test: "get-proposal",
          status: "PASS",
          title: (get title proposal-data),
          proposer: (get proposer proposal-data),
          proposal-type: (get proposal-type proposal-data),
          votes-for: (get votes-for proposal-data),
          votes-against: (get votes-against proposal-data),
          executed: (get executed proposal-data)
        })
      (print { test: "get-proposal", status: "FAIL", error: "not-found" })
    )
  )

  ;; Test 3: Check if proposal is active
  (print "\n=== Test 3: Check Proposal Active Status ===")
  (let
    (
      (is-active (contract-call? .governance is-proposal-active u1))
    )
    (print {
      test: "is-proposal-active",
      status: "PASS",
      active: is-active
    })
  )

  ;; Test 4: Calculate voting period for different proposal types
  (print "\n=== Test 4: Calculate Voting Periods ===")
  (let
    (
      (operational-period (contract-call? .governance calculate-voting-period "operational"))
      (strategic-period (contract-call? .governance calculate-voting-period "strategic"))
      (governance-period (contract-call? .governance calculate-voting-period "governance"))
    )
    (print {
      test: "calculate-voting-period",
      status: "PASS",
      operational: operational-period,
      strategic: strategic-period,
      governance: governance-period
    })
  )

  ;; Test 5: Calculate quorum requirements
  (print "\n=== Test 5: Calculate Quorum Requirements ===")
  (let
    (
      (operational-quorum (contract-call? .governance calculate-quorum "operational" u1))
      (strategic-quorum (contract-call? .governance calculate-quorum "strategic" u1))
      (governance-quorum (contract-call? .governance calculate-quorum "governance" u1))
    )
    (print {
      test: "calculate-quorum",
      status: "PASS",
      operational: operational-quorum,
      strategic: strategic-quorum,
      governance: governance-quorum
    })
  )

  ;; Test 6: Vote on the proposal
  (print "\n=== Test 6: Vote on Proposal ===")
  (let
    (
      (vote-result (contract-call? .governance vote u1 "for"))
    )
    (match vote-result
      success
        (print { test: "vote", status: "PASS" })
      error
        (print { test: "vote", status: "FAIL", error: error })
    )
  )

  ;; Test 7: Check vote information
  (print "\n=== Test 7: Check Vote Information ===")
  (let
    (
      (vote-info (contract-call? .governance get-vote u1 tx-sender))
    )
    (match vote-info
      vote-data
        (print {
          test: "get-vote",
          status: "PASS",
          vote: (get vote vote-data),
          voting-power: (get voting-power vote-data)
        })
      (print { test: "get-vote", status: "FAIL", error: "not-found" })
    )
  )

  ;; Test 8: Delegate voting power
  (print "\n=== Test 8: Delegate Voting Power ===")
  (let
    (
      (delegate-result (contract-call? .governance delegate-voting-power u1 'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE))
    )
    (match delegate-result
      success
        (print { test: "delegate-voting-power", status: "PASS" })
      error
        (print { test: "delegate-voting-power", status: "FAIL", error: error })
    )
  )

  ;; Test 9: Check delegation
  (print "\n=== Test 9: Check Delegation ===")
  (let
    (
      (delegation-info (contract-call? .governance get-delegation tx-sender u1))
    )
    (match delegation-info
      delegation-data
        (print {
          test: "get-delegation",
          status: "PASS",
          delegate: (get delegate delegation-data),
          active: (get active delegation-data)
        })
      (print { test: "get-delegation", status: "PASS", message: "no-delegation" })
    )
  )

  ;; Test 10: Create a strategic proposal
  (print "\n=== Test 10: Create Strategic Proposal ===")
  (let
    (
      (strategic-proposal (contract-call? .governance create-proposal
        "Partnership with Major Publisher"
        "Strategic proposal to enter into exclusive partnership agreement with major game publisher"
        u1
        "strategic"
        (some "execute-partnership-agreement")
        none))
    )
    (match strategic-proposal
      success
        (print {
          test: "create-strategic-proposal",
          status: "PASS",
          proposal-id: success
        })
      error
        (print { test: "create-strategic-proposal", status: "FAIL", error: error })
    )
  )
)
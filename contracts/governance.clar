;; Governance Contract
;; Decentralized decision-making system for tokenized game studios
;; Supports proposal creation, voting, and execution

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-proposal-expired (err u103))
(define-constant err-proposal-not-passed (err u104))
(define-constant err-insufficient-voting-power (err u105))
(define-constant err-proposal-already-executed (err u106))
(define-constant err-invalid-proposal-type (err u107))

;; Voting periods (in blocks)
(define-constant voting-period-operational u1440)    ;; ~24 hours
(define-constant voting-period-strategic u4320)      ;; ~3 days  
(define-constant voting-period-governance u10080)    ;; ~7 days

;; Quorum requirements (basis points)
(define-constant quorum-operational u5100)           ;; 51%
(define-constant quorum-strategic u6700)             ;; 67%
(define-constant quorum-governance u10000)           ;; 100%

;; Minimum voting power required to create proposals
(define-constant min-proposal-power u100000)         ;; Minimum tokens needed

;; Data variables
(define-data-var next-proposal-id uint u1)
(define-data-var total-proposals uint u0)

;; Proposal types
(define-constant proposal-type-operational "operational")
(define-constant proposal-type-strategic "strategic")
(define-constant proposal-type-financial "financial")
(define-constant proposal-type-governance "governance")

;; Proposal structure
(define-map proposals
  { proposal-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposer: principal,
    studio-id: uint,
    proposal-type: (string-ascii 20),
    votes-for: uint,
    votes-against: uint,
    votes-abstain: uint,
    total-voting-power: uint,
    start-block: uint,
    end-block: uint,
    executed: bool,
    execution-payload: (optional (string-ascii 200)),
    metadata-uri: (optional (string-ascii 200))
  }
)

;; Vote tracking
(define-map votes
  { proposal-id: uint, voter: principal }
  {
    voting-power: uint,
    vote: (string-ascii 10), ;; "for", "against", "abstain"
    timestamp: uint
  }
)

;; Delegation system
(define-map vote-delegations
  { delegator: principal, studio-id: uint }
  { delegate: principal, active: bool }
)

;; Proposal execution tracking
(define-map execution-results
  { proposal-id: uint }
  {
    executed-by: principal,
    execution-timestamp: uint,
    success: bool,
    result-data: (optional (string-ascii 200))
  }
)

;; Studio governance settings
(define-map studio-governance-settings
  { studio-id: uint }
  {
    voting-token-contract: principal,
    proposal-bond: uint,
    execution-delay: uint,
    custom-quorum-operational: (optional uint),
    custom-quorum-strategic: (optional uint),
    custom-quorum-governance: (optional uint)
  }
)

;; Read-only functions
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-delegation (delegator principal) (studio-id uint))
  (map-get? vote-delegations { delegator: delegator, studio-id: studio-id })
)

(define-read-only (get-execution-result (proposal-id uint))
  (map-get? execution-results { proposal-id: proposal-id })
)

(define-read-only (get-studio-governance-settings (studio-id uint))
  (map-get? studio-governance-settings { studio-id: studio-id })
)

(define-read-only (calculate-voting-period (proposal-type (string-ascii 20)))
  (if (is-eq proposal-type proposal-type-operational)
    voting-period-operational
    (if (is-eq proposal-type proposal-type-strategic)
      voting-period-strategic
      (if (is-eq proposal-type proposal-type-financial)
        voting-period-strategic
        (if (is-eq proposal-type proposal-type-governance)
          voting-period-governance
          voting-period-operational ;; default
        )
      )
    )
  )
)

(define-read-only (calculate-quorum (proposal-type (string-ascii 20)) (studio-id uint))
  (match (get-studio-governance-settings studio-id)
    settings
      (if (and (is-eq proposal-type proposal-type-operational)
               (is-some (get custom-quorum-operational settings)))
        (unwrap-panic (get custom-quorum-operational settings))
        (if (and (is-eq proposal-type proposal-type-strategic)
                 (is-some (get custom-quorum-strategic settings)))
          (unwrap-panic (get custom-quorum-strategic settings))
          (if (and (is-eq proposal-type proposal-type-governance)
                   (is-some (get custom-quorum-governance settings)))
            (unwrap-panic (get custom-quorum-governance settings))
            (if (is-eq proposal-type proposal-type-operational)
              quorum-operational
              (if (or (is-eq proposal-type proposal-type-strategic)
                      (is-eq proposal-type proposal-type-financial))
                quorum-strategic
                (if (is-eq proposal-type proposal-type-governance)
                  quorum-governance
                  quorum-operational ;; default
                )
              )
            )
          )
        )
      )
    ;; Default quorum if no custom settings
    (if (is-eq proposal-type proposal-type-operational)
      quorum-operational
      (if (or (is-eq proposal-type proposal-type-strategic)
              (is-eq proposal-type proposal-type-financial))
        quorum-strategic
        (if (is-eq proposal-type proposal-type-governance)
          quorum-governance
          quorum-operational ;; default
        )
      )
    )
  )
)

(define-read-only (is-proposal-active (proposal-id uint))
  (match (get-proposal proposal-id)
    proposal-data
      (and 
        (>= stacks-block-height (get start-block proposal-data))
        (<= stacks-block-height (get end-block proposal-data))
        (not (get executed proposal-data))
      )
    false
  )
)

(define-read-only (is-proposal-passed (proposal-id uint))
  (match (get-proposal proposal-id)
    proposal-data
      (let
        (
          (votes-for (get votes-for proposal-data))
          (votes-against (get votes-against proposal-data))
          (total-voting-power (get total-voting-power proposal-data))
          (proposal-type (get proposal-type proposal-data))
          (studio-id (get studio-id proposal-data))
          (required-quorum (calculate-quorum proposal-type studio-id))
          (participation (/ (* (+ votes-for votes-against) u10000) total-voting-power))
        )
        (and
          (> stacks-block-height (get end-block proposal-data))
          (>= participation required-quorum)
          (> votes-for votes-against)
        )
      )
    false
  )
)

(define-read-only (get-effective-voting-power (voter principal) (studio-id uint))
  ;; This would integrate with the ownership token contract to get actual voting power
  ;; For now, returning a placeholder that would be replaced with actual token balance
  u1000 ;; Placeholder
)

;; Public functions
(define-public (create-proposal
  (title (string-ascii 100))
  (description (string-ascii 500))
  (studio-id uint)
  (proposal-type (string-ascii 20))
  (execution-payload (optional (string-ascii 200)))
  (metadata-uri (optional (string-ascii 200)))
)
  (let
    (
      (proposal-id (var-get next-proposal-id))
      (proposer tx-sender)
      (voting-power (get-effective-voting-power proposer studio-id))
      (voting-period (calculate-voting-period proposal-type))
    )
    ;; Validations
    (asserts! (>= voting-power min-proposal-power) err-insufficient-voting-power)
    (asserts! (or 
      (is-eq proposal-type proposal-type-operational)
      (is-eq proposal-type proposal-type-strategic)
      (is-eq proposal-type proposal-type-financial)
      (is-eq proposal-type proposal-type-governance)
    ) err-invalid-proposal-type)
    
    ;; Create proposal
    (map-set proposals
      { proposal-id: proposal-id }
      {
        title: title,
        description: description,
        proposer: proposer,
        studio-id: studio-id,
        proposal-type: proposal-type,
        votes-for: u0,
        votes-against: u0,
        votes-abstain: u0,
        total-voting-power: u0, ;; Will be updated as people vote
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height voting-period),
        executed: false,
        execution-payload: execution-payload,
        metadata-uri: metadata-uri
      }
    )
    
    ;; Update counters
    (var-set next-proposal-id (+ proposal-id u1))
    (var-set total-proposals (+ (var-get total-proposals) u1))
    
    (print {
      action: "proposal-created",
      proposal-id: proposal-id,
      proposer: proposer,
      studio-id: studio-id,
      proposal-type: proposal-type,
      end-block: (+ stacks-block-height voting-period)
    })
    
    (ok proposal-id)
  )
)

(define-public (vote (proposal-id uint) (vote-choice (string-ascii 10)))
  (let
    (
      (voter tx-sender)
    )
    ;; Check if proposal exists and is active
    (asserts! (is-proposal-active proposal-id) err-proposal-expired)
    
    ;; Check if already voted
    (asserts! (is-none (get-vote proposal-id voter)) err-already-voted)
    
    ;; Validate vote choice
    (asserts! (or 
      (is-eq vote-choice "for")
      (is-eq vote-choice "against")
      (is-eq vote-choice "abstain")
    ) err-invalid-proposal-type)
    
    (match (get-proposal proposal-id)
      proposal-data
        (let
          (
            (studio-id (get studio-id proposal-data))
            (voting-power (get-effective-voting-power voter studio-id))
            (current-votes-for (get votes-for proposal-data))
            (current-votes-against (get votes-against proposal-data))
            (current-votes-abstain (get votes-abstain proposal-data))
            (current-total-power (get total-voting-power proposal-data))
          )
          ;; Record vote
          (map-set votes
            { proposal-id: proposal-id, voter: voter }
            {
              voting-power: voting-power,
              vote: vote-choice,
              timestamp: stacks-block-height
            }
          )
          
          ;; Update proposal vote counts
          (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal-data {
              votes-for: (if (is-eq vote-choice "for") 
                           (+ current-votes-for voting-power)
                           current-votes-for),
              votes-against: (if (is-eq vote-choice "against")
                               (+ current-votes-against voting-power)
                               current-votes-against),
              votes-abstain: (if (is-eq vote-choice "abstain")
                               (+ current-votes-abstain voting-power)
                               current-votes-abstain),
              total-voting-power: (+ current-total-power voting-power)
            })
          )
          
          (print {
            action: "vote-cast",
            proposal-id: proposal-id,
            voter: voter,
            vote: vote-choice,
            voting-power: voting-power
          })
          
          (ok true)
        )
      err-not-found
    )
  )
)

(define-public (execute-proposal (proposal-id uint))
  (begin
    ;; Check if proposal passed
    (asserts! (is-proposal-passed proposal-id) err-proposal-not-passed)
    
    (match (get-proposal proposal-id)
      proposal-data
        (begin
          ;; Check if already executed
          (asserts! (not (get executed proposal-data)) err-proposal-already-executed)
          
          ;; Mark as executed
          (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal-data { executed: true })
          )
          
          ;; Record execution
          (map-set execution-results
            { proposal-id: proposal-id }
            {
              executed-by: tx-sender,
              execution-timestamp: stacks-block-height,
              success: true,
              result-data: (get execution-payload proposal-data)
            }
          )
          
          (print {
            action: "proposal-executed",
            proposal-id: proposal-id,
            executor: tx-sender,
            proposal-type: (get proposal-type proposal-data)
          })
          
          (ok true)
        )
      err-not-found
    )
  )
)

(define-public (delegate-voting-power (studio-id uint) (delegate principal))
  (begin
    (map-set vote-delegations
      { delegator: tx-sender, studio-id: studio-id }
      { delegate: delegate, active: true }
    )
    
    (print {
      action: "voting-delegated",
      delegator: tx-sender,
      delegate: delegate,
      studio-id: studio-id
    })
    
    (ok true)
  )
)

(define-public (revoke-delegation (studio-id uint))
  (begin
    (map-delete vote-delegations { delegator: tx-sender, studio-id: studio-id })
    
    (print {
      action: "delegation-revoked",
      delegator: tx-sender,
      studio-id: studio-id
    })
    
    (ok true)
  )
)

;; Administrative functions
(define-public (set-studio-governance-settings
  (studio-id uint)
  (voting-token-contract principal)
  (proposal-bond uint)
  (execution-delay uint)
  (custom-quorum-operational (optional uint))
  (custom-quorum-strategic (optional uint))
  (custom-quorum-governance (optional uint))
)
  (begin
    ;; Only contract owner or studio admin can set these
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set studio-governance-settings
      { studio-id: studio-id }
      {
        voting-token-contract: voting-token-contract,
        proposal-bond: proposal-bond,
        execution-delay: execution-delay,
        custom-quorum-operational: custom-quorum-operational,
        custom-quorum-strategic: custom-quorum-strategic,
        custom-quorum-governance: custom-quorum-governance
      }
    )
    
    (ok true)
  )
)

(define-public (emergency-cancel-proposal (proposal-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (match (get-proposal proposal-id)
      proposal-data
        (begin
          (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal-data { end-block: stacks-block-height })
          )
          
          (print {
            action: "proposal-cancelled",
            proposal-id: proposal-id,
            cancelled-by: tx-sender
          })
          
          (ok true)
        )
      err-not-found
    )
  )
)
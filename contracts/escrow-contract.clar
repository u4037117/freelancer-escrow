;; Freelancer Escrow Smart Contract
;; Milestone-based payment system with dispute resolution

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-project-not-funded (err u107))
(define-constant err-milestone-not-submitted (err u108))
(define-constant err-milestone-already-approved (err u109))
(define-constant err-no-freelancer-assigned (err u110))
(define-constant err-invalid-milestone (err u111))
(define-constant err-project-complete (err u112))
(define-constant err-dispute-exists (err u113))
(define-constant err-no-earnings (err u114))

;; Data Variables
(define-data-var project-counter uint u0)
(define-data-var milestone-counter uint u0)
(define-data-var dispute-counter uint u0)

;; Data Maps
(define-map projects
  { project-id: uint }
  {
    client: principal,
    freelancer: (optional principal),
    total-amount: uint,
    funded-amount: uint,
    paid-amount: uint,
    milestone-count: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map milestones
  { milestone-id: uint }
  {
    project-id: uint,
    amount: uint,
    description: (string-utf8 256),
    status: (string-ascii 20),
    submitted-at: (optional uint),
    approved-at: (optional uint),
    submission-proof: (optional (string-utf8 512))
  }
)

(define-map project-milestones
  { project-id: uint, milestone-index: uint }
  { milestone-id: uint }
)

(define-map escrow-balances
  { project-id: uint }
  { balance: uint }
)

(define-map freelancer-earnings
  { freelancer: principal, project-id: uint }
  { earned: uint, withdrawn: uint }
)

(define-map disputes
  { dispute-id: uint }
  {
    project-id: uint,
    milestone-id: uint,
    raised-by: principal,
    reason: (string-utf8 512),
    status: (string-ascii 20),
    resolved-at: (optional uint),
    resolution: (optional (string-utf8 256))
  }
)

(define-map milestone-disputes
  { milestone-id: uint }
  { dispute-id: uint }
)

;; Private Functions

(define-private (increment-project-counter)
  (let ((current (var-get project-counter)))
    (var-set project-counter (+ current u1))
    current
  )
)

(define-private (increment-milestone-counter)
  (let ((current (var-get milestone-counter)))
    (var-set milestone-counter (+ current u1))
    current
  )
)

(define-private (increment-dispute-counter)
  (let ((current (var-get dispute-counter)))
    (var-set dispute-counter (+ current u1))
    current
  )
)

(define-private (is-project-client (project-id uint) (caller principal))
  (match (map-get? projects { project-id: project-id })
    project (is-eq (get client project) caller)
    false
  )
)

(define-private (is-project-freelancer (project-id uint) (caller principal))
  (match (map-get? projects { project-id: project-id })
    project 
      (match (get freelancer project)
        freelancer-addr (is-eq freelancer-addr caller)
        false
      )
    false
  )
)

(define-private (get-project-status (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project (some (get status project))
    none
  )
)

(define-private (get-milestone-status (milestone-id uint))
  (match (map-get? milestones { milestone-id: milestone-id })
    milestone (some (get status milestone))
    none
  )
)

(define-private (update-project-status (project-id uint) (new-status (string-ascii 20)))
  (match (map-get? projects { project-id: project-id })
    project
      (ok (map-set projects 
        { project-id: project-id }
        (merge project { status: new-status })
      ))
    (err err-not-found)
  )
)

(define-private (update-milestone-status (milestone-id uint) (new-status (string-ascii 20)))
  (match (map-get? milestones { milestone-id: milestone-id })
    milestone
      (ok (map-set milestones
        { milestone-id: milestone-id }
        (merge milestone { status: new-status })
      ))
    (err err-not-found)
  )
)


;; Public Functions

(define-public (create-project (total-amount uint) (milestone-descriptions (list 10 (string-utf8 256))) (milestone-amounts (list 10 uint)))
  (let
    (
      (project-id (increment-project-counter))
      (milestone-count (len milestone-descriptions))
      (amounts-count (len milestone-amounts))
    )
    (asserts! (> total-amount u0) err-invalid-amount)
    (asserts! (is-eq milestone-count amounts-count) err-invalid-milestone)
    (asserts! (> milestone-count u0) err-invalid-milestone)
    
    (map-set projects
      { project-id: project-id }
      {
        client: tx-sender,
        freelancer: none,
        total-amount: total-amount,
        funded-amount: u0,
        paid-amount: u0,
        milestone-count: milestone-count,
        status: "created",
        created-at: stacks-block-height
      }
    )
    
    (map-set escrow-balances
      { project-id: project-id }
      { balance: u0 }
    )
    
    (create-milestones-batch project-id milestone-descriptions milestone-amounts u0)
    
    (ok project-id)
  )
)

(define-private (create-milestones-batch 
  (project-id uint) 
  (descriptions (list 10 (string-utf8 256))) 
  (amounts (list 10 uint))
  (start-index uint)
)
  (fold create-milestone-fold 
    descriptions
    { 
      project-id: project-id, 
      amounts: amounts, 
      index: start-index,
      success: true
    }
  )
)

(define-private (create-milestone-fold
  (description (string-utf8 256))
  (state { project-id: uint, amounts: (list 10 uint), index: uint, success: bool })
)
  (let
    (
      (milestone-id (increment-milestone-counter))
      (project-id (get project-id state))
      (current-index (get index state))
      (amount (unwrap! (element-at (get amounts state) current-index) state))
    )
    (if (get success state)
      (begin
        (map-set milestones
          { milestone-id: milestone-id }
          {
            project-id: project-id,
            amount: amount,
            description: description,
            status: "pending",
            submitted-at: none,
            approved-at: none,
            submission-proof: none
          }
        )
        
        (map-set project-milestones
          { project-id: project-id, milestone-index: current-index }
          { milestone-id: milestone-id }
        )
        
        (merge state { index: (+ current-index u1) })
      )
      state
    )
  )
)

(define-public (assign-freelancer (project-id uint) (freelancer principal))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-project-client project-id tx-sender) err-unauthorized)
    (asserts! (is-none (get freelancer project)) err-already-exists)
    (asserts! (is-eq (get status project) "created") err-invalid-status)
    
    (map-set projects
      { project-id: project-id }
      (merge project { freelancer: (some freelancer) })
    )
    
    (ok true)
  )
)

(define-public (fund-escrow (project-id uint) (amount uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (escrow (unwrap! (map-get? escrow-balances { project-id: project-id }) err-not-found))
      (new-funded (+ (get funded-amount project) amount))
      (new-balance (+ (get balance escrow) amount))
    )
    (asserts! (is-project-client project-id tx-sender) err-unauthorized)
    (asserts! (<= new-funded (get total-amount project)) err-invalid-amount)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set projects
      { project-id: project-id }
      (merge project { funded-amount: new-funded, status: "funded" })
    )
    
    (map-set escrow-balances
      { project-id: project-id }
      { balance: new-balance }
    )
    
    (ok true)
  )
)

(define-public (submit-milestone (milestone-id uint) (proof (string-utf8 512)))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (project-id (get project-id milestone))
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-project-freelancer project-id tx-sender) err-unauthorized)
    (asserts! (is-eq (get status milestone) "pending") err-invalid-status)
    (asserts! (is-eq (get status project) "funded") err-project-not-funded)
    
    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone { 
        status: "submitted",
        submitted-at: (some stacks-block-height),
        submission-proof: (some proof)
      })
    )
    
    (ok true)
  )
)

(define-public (approve-milestone (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (project-id (get project-id milestone))
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (escrow (unwrap! (map-get? escrow-balances { project-id: project-id }) err-not-found))
      (freelancer-addr (unwrap! (get freelancer project) err-no-freelancer-assigned))
      (milestone-amount (get amount milestone))
      (earnings-key { freelancer: freelancer-addr, project-id: project-id })
      (current-earnings (default-to { earned: u0, withdrawn: u0 } (map-get? freelancer-earnings earnings-key)))
    )
    (asserts! (is-project-client project-id tx-sender) err-unauthorized)
    (asserts! (is-eq (get status milestone) "submitted") err-milestone-not-submitted)
    (asserts! (>= (get balance escrow) milestone-amount) err-insufficient-funds)
    
    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone { 
        status: "approved",
        approved-at: (some stacks-block-height)
      })
    )
    
    (map-set escrow-balances
      { project-id: project-id }
      { balance: (- (get balance escrow) milestone-amount) }
    )
    
    (map-set projects
      { project-id: project-id }
      (merge project { paid-amount: (+ (get paid-amount project) milestone-amount) })
    )
    
    (map-set freelancer-earnings
      earnings-key
      { earned: (+ (get earned current-earnings) milestone-amount), withdrawn: (get withdrawn current-earnings) }
    )
    
    (ok true)
  )
)

(define-public (reject-milestone (milestone-id uint) (feedback (string-utf8 256)))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (project-id (get project-id milestone))
    )
    (asserts! (is-project-client project-id tx-sender) err-unauthorized)
    (asserts! (is-eq (get status milestone) "submitted") err-milestone-not-submitted)
    
    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone { status: "pending", submission-proof: (some feedback) })
    )
    
    (ok true)
  )
)

(define-public (raise-dispute (milestone-id uint) (reason (string-utf8 512)))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (project-id (get project-id milestone))
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (dispute-id (increment-dispute-counter))
      (is-client (is-project-client project-id tx-sender))
      (is-freelancer (is-project-freelancer project-id tx-sender))
    )
    (asserts! (or is-client is-freelancer) err-unauthorized)
    (asserts! (is-none (map-get? milestone-disputes { milestone-id: milestone-id })) err-dispute-exists)
    
    (map-set disputes
      { dispute-id: dispute-id }
      {
        project-id: project-id,
        milestone-id: milestone-id,
        raised-by: tx-sender,
        reason: reason,
        status: "open",
        resolved-at: none,
        resolution: none
      }
    )
    
    (map-set milestone-disputes
      { milestone-id: milestone-id }
      { dispute-id: dispute-id }
    )
    
    (unwrap! (update-project-status project-id "disputed") err-invalid-status)
    
    (ok dispute-id)
  )
)

(define-public (resolve-dispute (dispute-id uint) (resolution (string-utf8 256)) (should-approve bool))
  (let
    (
      (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) err-not-found))
      (milestone-id (get milestone-id dispute))
      (project-id (get project-id dispute))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status dispute) "open") err-invalid-status)
    
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute {
        status: "resolved",
        resolved-at: (some stacks-block-height),
        resolution: (some resolution)
      })
    )
    
    (if should-approve
      (begin
        (try! (approve-milestone milestone-id))
        (unwrap! (update-project-status project-id "funded") err-invalid-status)
      )
      (begin
        (unwrap! (update-milestone-status milestone-id "pending") err-invalid-status)
        (unwrap! (update-project-status project-id "funded") err-invalid-status)
      )
    )
    
    (ok true)
  )
)

(define-public (cancel-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (escrow (unwrap! (map-get? escrow-balances { project-id: project-id }) err-not-found))
      (refund-amount (get balance escrow))
      (client (get client project))
    )
    (asserts! (is-project-client project-id tx-sender) err-unauthorized)
    (asserts! (or (is-eq (get status project) "created") (is-eq (get status project) "funded")) err-invalid-status)
    
    (if (> refund-amount u0)
      (try! (as-contract (stx-transfer? refund-amount tx-sender client)))
      true
    )
    
    (map-set escrow-balances
      { project-id: project-id }
      { balance: u0 }
    )
    
    (unwrap! (update-project-status project-id "cancelled") err-invalid-status)
    
    (ok refund-amount)
  )
)

(define-public (complete-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-project-client project-id tx-sender) err-unauthorized)
    (asserts! (is-eq (get status project) "funded") err-invalid-status)
    (asserts! (is-eq (get paid-amount project) (get total-amount project)) err-invalid-status)
    
    (unwrap! (update-project-status project-id "completed") err-invalid-status)
    
    (ok true)
  )
)

(define-public (withdraw-payment (project-id uint))
  (let
    (
      (earnings-key { freelancer: tx-sender, project-id: project-id })
      (earnings (unwrap! (map-get? freelancer-earnings earnings-key) err-no-earnings))
      (withdrawable (- (get earned earnings) (get withdrawn earnings)))
    )
    (asserts! (> withdrawable u0) err-no-earnings)
    
    (try! (as-contract (stx-transfer? withdrawable tx-sender tx-sender)))
    
    (map-set freelancer-earnings
      earnings-key
      { earned: (get earned earnings), withdrawn: (+ (get withdrawn earnings) withdrawable) }
    )
    
    (ok withdrawable)
  )
)

;; Read-Only Functions

(define-read-only (get-project (project-id uint))
  (ok (map-get? projects { project-id: project-id }))
)

(define-read-only (get-milestone (milestone-id uint))
  (ok (map-get? milestones { milestone-id: milestone-id }))
)

(define-read-only (get-project-balance (project-id uint))
  (ok (map-get? escrow-balances { project-id: project-id }))
)

(define-read-only (get-freelancer-earnings (freelancer principal) (project-id uint))
  (ok (map-get? freelancer-earnings { freelancer: freelancer, project-id: project-id }))
)

(define-read-only (is-milestone-approved (milestone-id uint))
  (match (get-milestone-status milestone-id)
    status (ok (is-eq status "approved"))
    (ok false)
  )
)

(define-read-only (get-dispute-info (dispute-id uint))
  (ok (map-get? disputes { dispute-id: dispute-id }))
)

(define-read-only (get-project-milestone (project-id uint) (milestone-index uint))
  (ok (map-get? project-milestones { project-id: project-id, milestone-index: milestone-index }))
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; title: escrow-contract
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;


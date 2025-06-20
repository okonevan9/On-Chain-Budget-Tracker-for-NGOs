(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_GOAL_NOT_MET (err u104))
(define-constant ERR_ALREADY_EXISTS (err u105))
(define-constant ERR_INVALID_STATUS (err u106))
(define-constant ERR_DEADLINE_PASSED (err u107))

(define-data-var next-project-id uint u1)
(define-data-var next-milestone-id uint u1)

(define-map projects
  uint
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    ngo-address: principal,
    total-budget: uint,
    allocated-funds: uint,
    spent-funds: uint,
    created-at: uint,
    status: (string-ascii 20)
  }
)

(define-map milestones
  uint
  {
    project-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 300),
    target-amount: uint,
    allocated-amount: uint,
    spent-amount: uint,
    deadline: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map project-funders
  { project-id: uint, funder: principal }
  { amount: uint, funded-at: uint }
)

(define-map milestone-approvals
  { milestone-id: uint, approver: principal }
  { approved: bool, approved-at: uint }
)

(define-map ngo-admins
  principal
  bool
)

(define-public (register-ngo (ngo-address principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (ok (map-set ngo-admins ngo-address true))
  )
)

(define-public (create-project (name (string-ascii 100)) (description (string-ascii 500)) (total-budget uint))
  (let ((project-id (var-get next-project-id)))
    (begin
      (asserts! (> total-budget u0) ERR_INVALID_AMOUNT)
      (asserts! (default-to false (map-get? ngo-admins tx-sender)) ERR_UNAUTHORIZED)
      (map-set projects project-id {
        name: name,
        description: description,
        ngo-address: tx-sender,
        total-budget: total-budget,
        allocated-funds: u0,
        spent-funds: u0,
        created-at: stacks-block-height,
        status: "active"
      })
      (var-set next-project-id (+ project-id u1))
      (ok project-id)
    )
  )
)

(define-public (fund-project (project-id uint) (amount uint))
  (let ((project (unwrap! (map-get? projects project-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (> amount u0) ERR_INVALID_AMOUNT)
      (asserts! (is-eq (get status project) "active") ERR_INVALID_STATUS)
      (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
      (map-set project-funders { project-id: project-id, funder: tx-sender } {
        amount: (+ amount (get amount (default-to { amount: u0, funded-at: u0 } 
          (map-get? project-funders { project-id: project-id, funder: tx-sender })))),
        funded-at: stacks-block-height
      })
      (map-set projects project-id (merge project {
        allocated-funds: (+ (get allocated-funds project) amount)
      }))
      (ok true)
    )
  )
)

(define-public (create-milestone (project-id uint) (title (string-ascii 100)) (description (string-ascii 300)) (target-amount uint) (deadline uint))
  (let ((project (unwrap! (map-get? projects project-id) ERR_NOT_FOUND))
        (milestone-id (var-get next-milestone-id)))
    (begin
      (asserts! (is-eq tx-sender (get ngo-address project)) ERR_UNAUTHORIZED)
      (asserts! (> target-amount u0) ERR_INVALID_AMOUNT)
      (asserts! (> deadline stacks-block-height) ERR_DEADLINE_PASSED)
      (asserts! (is-eq (get status project) "active") ERR_INVALID_STATUS)
      (map-set milestones milestone-id {
        project-id: project-id,
        title: title,
        description: description,
        target-amount: target-amount,
        allocated-amount: u0,
        spent-amount: u0,
        deadline: deadline,
        status: "pending",
        created-at: stacks-block-height
      })
      (var-set next-milestone-id (+ milestone-id u1))
      (ok milestone-id)
    )
  )
)

(define-public (approve-milestone (milestone-id uint))
  (let ((milestone (unwrap! (map-get? milestones milestone-id) ERR_NOT_FOUND))
        (project (unwrap! (map-get? projects (get project-id milestone)) ERR_NOT_FOUND)))
    (begin
      (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-eq tx-sender (get ngo-address project))) ERR_UNAUTHORIZED)
      (asserts! (is-eq (get status milestone) "pending") ERR_INVALID_STATUS)
      (asserts! (< stacks-block-height (get deadline milestone)) ERR_DEADLINE_PASSED)
      (map-set milestone-approvals { milestone-id: milestone-id, approver: tx-sender } {
        approved: true,
        approved-at: stacks-block-height
      })
      (map-set milestones milestone-id (merge milestone {
        status: "approved"
      }))
      (ok true)
    )
  )
)

(define-public (allocate-funds-to-milestone (milestone-id uint) (amount uint))
  (let ((milestone (unwrap! (map-get? milestones milestone-id) ERR_NOT_FOUND))
        (project (unwrap! (map-get? projects (get project-id milestone)) ERR_NOT_FOUND)))
    (begin
      (asserts! (is-eq tx-sender (get ngo-address project)) ERR_UNAUTHORIZED)
      (asserts! (is-eq (get status milestone) "approved") ERR_INVALID_STATUS)
      (asserts! (> amount u0) ERR_INVALID_AMOUNT)
      (asserts! (<= amount (- (get allocated-funds project) (get spent-funds project))) ERR_INSUFFICIENT_FUNDS)
      (map-set milestones milestone-id (merge milestone {
        allocated-amount: (+ (get allocated-amount milestone) amount)
      }))
      (ok true)
    )
  )
)

(define-public (spend-milestone-funds (milestone-id uint) (amount uint) (description (string-ascii 200)))
  (let ((milestone (unwrap! (map-get? milestones milestone-id) ERR_NOT_FOUND))
        (project (unwrap! (map-get? projects (get project-id milestone)) ERR_NOT_FOUND)))
    (begin
      (asserts! (is-eq tx-sender (get ngo-address project)) ERR_UNAUTHORIZED)
      (asserts! (is-eq (get status milestone) "approved") ERR_INVALID_STATUS)
      (asserts! (> amount u0) ERR_INVALID_AMOUNT)
      (asserts! (<= amount (- (get allocated-amount milestone) (get spent-amount milestone))) ERR_INSUFFICIENT_FUNDS)
      (try! (as-contract (stx-transfer? amount tx-sender (get ngo-address project))))
      (map-set milestones milestone-id (merge milestone {
        spent-amount: (+ (get spent-amount milestone) amount)
      }))
      (map-set projects (get project-id milestone) (merge project {
        spent-funds: (+ (get spent-funds project) amount)
      }))
      (ok true)
    )
  )
)

(define-public (complete-milestone (milestone-id uint))
  (let ((milestone (unwrap! (map-get? milestones milestone-id) ERR_NOT_FOUND))
        (project (unwrap! (map-get? projects (get project-id milestone)) ERR_NOT_FOUND)))
    (begin
      (asserts! (is-eq tx-sender (get ngo-address project)) ERR_UNAUTHORIZED)
      (asserts! (is-eq (get status milestone) "approved") ERR_INVALID_STATUS)
      (asserts! (>= (get spent-amount milestone) (get target-amount milestone)) ERR_GOAL_NOT_MET)
      (map-set milestones milestone-id (merge milestone {
        status: "completed"
      }))
      (ok true)
    )
  )
)

(define-public (close-project (project-id uint))
  (let ((project (unwrap! (map-get? projects project-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (is-eq tx-sender (get ngo-address project)) ERR_UNAUTHORIZED)
      (asserts! (is-eq (get status project) "active") ERR_INVALID_STATUS)
      (map-set projects project-id (merge project {
        status: "closed"
      }))
      (ok true)
    )
  )
)

(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones milestone-id)
)

(define-read-only (get-project-funding (project-id uint) (funder principal))
  (map-get? project-funders { project-id: project-id, funder: funder })
)

(define-read-only (get-milestone-approval (milestone-id uint) (approver principal))
  (map-get? milestone-approvals { milestone-id: milestone-id, approver: approver })
)

(define-read-only (is-ngo-registered (ngo-address principal))
  (default-to false (map-get? ngo-admins ngo-address))
)

(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)

(define-read-only (get-next-project-id)
  (var-get next-project-id)
)

(define-read-only (get-next-milestone-id)
  (var-get next-milestone-id)
)

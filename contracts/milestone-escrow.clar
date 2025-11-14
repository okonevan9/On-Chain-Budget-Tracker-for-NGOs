(define-constant ERR_UNAUTHORIZED (err u400))
(define-constant ERR_NOT_FOUND (err u401))
(define-constant ERR_INVALID_AMOUNT (err u402))
(define-constant ERR_ESCROW_LOCKED (err u403))
(define-constant ERR_DEADLINE_NOT_PASSED (err u404))
(define-constant ERR_ALREADY_RELEASED (err u405))
(define-constant ERR_NOT_APPROVED (err u406))

(define-data-var next-escrow-id uint u1)

(define-map milestone-escrows
  uint
  {
    milestone-id: uint,
    ngo-recipient: principal,
    escrow-amount: uint,
    lock-until: uint,
    created-at: uint,
    is-released: bool,
    release-condition: (string-ascii 20)
  }
)

(define-map escrow-deposits
  { escrow-id: uint, depositor: principal }
  { amount: uint, deposited-at: uint }
)

(define-public (create-milestone-escrow 
  (milestone-id uint) 
  (ngo-recipient principal) 
  (lock-until uint))
  (let ((escrow-id (var-get next-escrow-id)))
    (begin
      (asserts! (> lock-until stacks-block-height) ERR_INVALID_AMOUNT)
      (map-set milestone-escrows escrow-id {
        milestone-id: milestone-id,
        ngo-recipient: ngo-recipient,
        escrow-amount: u0,
        lock-until: lock-until,
        created-at: stacks-block-height,
        is-released: false,
        release-condition: "pending"
      })
      (var-set next-escrow-id (+ escrow-id u1))
      (ok escrow-id)
    )
  )
)

(define-public (deposit-to-escrow (escrow-id uint) (amount uint))
  (let ((escrow (unwrap! (map-get? milestone-escrows escrow-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (> amount u0) ERR_INVALID_AMOUNT)
      (asserts! (not (get is-released escrow)) ERR_ALREADY_RELEASED)
      (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
      (map-set escrow-deposits { escrow-id: escrow-id, depositor: tx-sender } {
        amount: amount,
        deposited-at: stacks-block-height
      })
      (map-set milestone-escrows escrow-id (merge escrow {
        escrow-amount: (+ (get escrow-amount escrow) amount)
      }))
      (ok true)
    )
  )
)

(define-public (release-escrow-on-approval (escrow-id uint))
  (let ((escrow (unwrap! (map-get? milestone-escrows escrow-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (not (get is-released escrow)) ERR_ALREADY_RELEASED)
      (asserts! (>= stacks-block-height (get lock-until escrow)) ERR_ESCROW_LOCKED)
      (asserts! (is-milestone-approved (get milestone-id escrow)) ERR_NOT_APPROVED)
      (try! (as-contract (stx-transfer? (get escrow-amount escrow) tx-sender (get ngo-recipient escrow))))
      (map-set milestone-escrows escrow-id (merge escrow {
        is-released: true,
        release-condition: "approved"
      }))
      (ok (get escrow-amount escrow))
    )
  )
)

(define-public (reclaim-failed-escrow (escrow-id uint))
  (let ((escrow (unwrap! (map-get? milestone-escrows escrow-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (not (get is-released escrow)) ERR_ALREADY_RELEASED)
      (asserts! (> stacks-block-height (+ (get lock-until escrow) u1440)) ERR_DEADLINE_NOT_PASSED)
      (map-set milestone-escrows escrow-id (merge escrow {
        is-released: true,
        release-condition: "expired"
      }))
      (ok true)
    )
  )
)

(define-private (is-milestone-approved (milestone-id uint))
  (match (contract-call? .On-Chain-Budget-Tracker get-milestone milestone-id)
    milestone-data (is-eq (get status milestone-data) "approved")
    false
  )
)

(define-read-only (get-escrow (escrow-id uint))
  (map-get? milestone-escrows escrow-id)
)

(define-read-only (get-escrow-deposit (escrow-id uint) (depositor principal))
  (map-get? escrow-deposits { escrow-id: escrow-id, depositor: depositor })
)

(define-read-only (check-escrow-status (escrow-id uint))
  (match (map-get? milestone-escrows escrow-id)
    escrow (ok {
      can-release: (and 
        (>= stacks-block-height (get lock-until escrow))
        (not (get is-released escrow))
        (is-milestone-approved (get milestone-id escrow))
      ),
      is-expired: (> stacks-block-height (+ (get lock-until escrow) u1440)),
      amount-locked: (get escrow-amount escrow),
      release-status: (get release-condition escrow)
    })
    ERR_NOT_FOUND
  )
)

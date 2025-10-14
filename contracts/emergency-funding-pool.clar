(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_NOT_FOUND (err u201))
(define-constant ERR_INVALID_AMOUNT (err u202))
(define-constant ERR_VOTING_CLOSED (err u203))
(define-constant ERR_ALREADY_VOTED (err u204))

(define-data-var total-pool-balance uint u0)
(define-data-var next-request-id uint u1)
(define-data-var voting-period uint u144)

(define-map emergency-requests
  uint
  {
    ngo: principal,
    amount: uint,
    description: (string-ascii 300),
    disaster-type: (string-ascii 50),
    urgency-level: uint,
    votes-for: uint,
    votes-against: uint,
    total-voting-weight: uint,
    created-at: uint,
    expires-at: uint,
    approved: bool,
    funded: bool
  }
)

(define-map donor-contributions
  principal
  { total-contributed: uint, contribution-count: uint }
)

(define-map request-votes
  { request-id: uint, voter: principal }
  { vote: bool, weight: uint, voted-at: uint }
)

(define-public (contribute-to-pool (amount uint))
  (let ((current-contrib (default-to { total-contributed: u0, contribution-count: u0 }
                         (map-get? donor-contributions tx-sender))))
    (begin
      (asserts! (> amount u0) ERR_INVALID_AMOUNT)
      (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
      (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
      (map-set donor-contributions tx-sender {
        total-contributed: (+ (get total-contributed current-contrib) amount),
        contribution-count: (+ (get contribution-count current-contrib) u1)
      })
      (ok true)
    )
  )
)

(define-public (request-emergency-funding 
  (amount uint) 
  (description (string-ascii 300)) 
  (disaster-type (string-ascii 50)) 
  (urgency-level uint))
  (let ((request-id (var-get next-request-id)))
    (begin
      (asserts! (> amount u0) ERR_INVALID_AMOUNT)
      (asserts! (<= urgency-level u5) ERR_INVALID_AMOUNT)
      (asserts! (<= amount (var-get total-pool-balance)) ERR_INVALID_AMOUNT)
      (map-set emergency-requests request-id {
        ngo: tx-sender,
        amount: amount,
        description: description,
        disaster-type: disaster-type,
        urgency-level: urgency-level,
        votes-for: u0,
        votes-against: u0,
        total-voting-weight: u0,
        created-at: stacks-block-height,
        expires-at: (+ stacks-block-height (var-get voting-period)),
        approved: false,
        funded: false
      })
      (var-set next-request-id (+ request-id u1))
      (ok request-id)
    )
  )
)

(define-public (vote-on-request (request-id uint) (vote bool))
  (let ((request (unwrap! (map-get? emergency-requests request-id) ERR_NOT_FOUND))
        (voter-weight (get-voter-weight tx-sender)))
    (begin
      (asserts! (< stacks-block-height (get expires-at request)) ERR_VOTING_CLOSED)
      (asserts! (is-none (map-get? request-votes { request-id: request-id, voter: tx-sender })) ERR_ALREADY_VOTED)
      (map-set request-votes { request-id: request-id, voter: tx-sender } {
        vote: vote,
        weight: voter-weight,
        voted-at: stacks-block-height
      })
      (map-set emergency-requests request-id (merge request {
        votes-for: (if vote (+ (get votes-for request) voter-weight) (get votes-for request)),
        votes-against: (if vote (get votes-against request) (+ (get votes-against request) voter-weight)),
        total-voting-weight: (+ (get total-voting-weight request) voter-weight)
      }))
      (ok true)
    )
  )
)

(define-public (finalize-request (request-id uint))
  (let ((request (unwrap! (map-get? emergency-requests request-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (>= stacks-block-height (get expires-at request)) ERR_VOTING_CLOSED)
      (asserts! (not (get funded request)) ERR_ALREADY_VOTED)
      (let ((approval-threshold (/ (* (get total-voting-weight request) u66) u100)))
        (if (>= (get votes-for request) approval-threshold)
          (begin
            (try! (as-contract (stx-transfer? (get amount request) tx-sender (get ngo request))))
            (var-set total-pool-balance (- (var-get total-pool-balance) (get amount request)))
            (map-set emergency-requests request-id (merge request { approved: true, funded: true }))
            (ok true)
          )
          (begin
            (map-set emergency-requests request-id (merge request { approved: false, funded: false }))
            (ok false)
          )
        )
      )
    )
  )
)

(define-read-only (get-voter-weight (voter principal))
  (let ((contrib-data (map-get? donor-contributions voter)))
    (match contrib-data
      data (+ u1 (/ (get total-contributed data) u100000))
      u1
    )
  )
)

(define-read-only (get-emergency-request (request-id uint))
  (map-get? emergency-requests request-id)
)

(define-read-only (get-pool-balance)
  (var-get total-pool-balance)
)

(define-read-only (get-donor-stats (donor principal))
  (map-get? donor-contributions donor)
)

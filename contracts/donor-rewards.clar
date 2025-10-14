(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_NOT_FOUND (err u301))
(define-constant ERR_INVALID_AMOUNT (err u302))
(define-constant ERR_ALREADY_CLAIMED (err u303))

(define-data-var total-rewards-issued uint u0)
(define-data-var next-achievement-id uint u1)

(define-map donor-profiles
  principal
  {
    total-donated: uint,
    donation-count: uint,
    reward-points: uint,
    current-tier: (string-ascii 20),
    lifetime-achievements: uint,
    last-donation-block: uint,
    streak-count: uint
  }
)

(define-map tier-benefits
  (string-ascii 20)
  { min-points: uint, multiplier: uint, priority-level: uint }
)

(define-map achievements
  uint
  {
    donor: principal,
    achievement-type: (string-ascii 50),
    points-earned: uint,
    earned-at: uint,
    claimed: bool
  }
)

(define-map donation-history
  { donor: principal, donation-number: uint }
  { amount: uint, points-earned: uint, timestamp: uint }
)

(map-set tier-benefits "bronze" { min-points: u100, multiplier: u110, priority-level: u1 })
(map-set tier-benefits "silver" { min-points: u500, multiplier: u125, priority-level: u2 })
(map-set tier-benefits "gold" { min-points: u2000, multiplier: u150, priority-level: u3 })
(map-set tier-benefits "diamond" { min-points: u10000, multiplier: u200, priority-level: u4 })

(define-private (calculate-base-points (amount uint))
  (/ amount u10000)
)

(define-private (get-tier-from-points (points uint))
  (if (>= points u10000) "diamond"
    (if (>= points u2000) "gold"
      (if (>= points u500) "silver"
        (if (>= points u100) "bronze" "starter"))))
)

(define-private (get-streak-bonus (streak uint))
  (if (>= streak u10) u50
    (if (>= streak u5) u25
      (if (>= streak u3) u10 u0)))
)

(define-public (record-donation (donor principal) (amount uint))
  (let (
    (profile (default-to 
      { total-donated: u0, donation-count: u0, reward-points: u0, current-tier: "starter", 
        lifetime-achievements: u0, last-donation-block: u0, streak-count: u0 }
      (map-get? donor-profiles donor)))
    (base-points (calculate-base-points amount))
    (new-streak (if (< (- stacks-block-height (get last-donation-block profile)) u1000) 
                   (+ (get streak-count profile) u1) u1))
    (streak-bonus (get-streak-bonus new-streak))
    (total-points (+ base-points streak-bonus))
    (new-total-points (+ (get reward-points profile) total-points))
    (new-tier (get-tier-from-points new-total-points))
    (new-donation-count (+ (get donation-count profile) u1))
  )
  (begin
    (map-set donor-profiles donor {
      total-donated: (+ (get total-donated profile) amount),
      donation-count: new-donation-count,
      reward-points: new-total-points,
      current-tier: new-tier,
      lifetime-achievements: (get lifetime-achievements profile),
      last-donation-block: stacks-block-height,
      streak-count: new-streak
    })
    (map-set donation-history { donor: donor, donation-number: new-donation-count } {
      amount: amount,
      points-earned: total-points,
      timestamp: stacks-block-height
    })
    (var-set total-rewards-issued (+ (var-get total-rewards-issued) total-points))
    (ok { points-earned: total-points, new-tier: new-tier, streak: new-streak })
  ))
)

(define-public (claim-milestone-achievement (donor principal) (achievement-type (string-ascii 50)))
  (let (
    (profile (unwrap! (map-get? donor-profiles donor) ERR_NOT_FOUND))
    (achievement-id (var-get next-achievement-id))
    (bonus-points u100)
  )
  (begin
    (map-set achievements achievement-id {
      donor: donor,
      achievement-type: achievement-type,
      points-earned: bonus-points,
      earned-at: stacks-block-height,
      claimed: true
    })
    (map-set donor-profiles donor (merge profile {
      reward-points: (+ (get reward-points profile) bonus-points),
      lifetime-achievements: (+ (get lifetime-achievements profile) u1)
    }))
    (var-set next-achievement-id (+ achievement-id u1))
    (ok achievement-id)
  ))
)

(define-read-only (get-donor-profile (donor principal))
  (map-get? donor-profiles donor)
)

(define-read-only (get-donor-tier-benefits (donor principal))
  (match (map-get? donor-profiles donor)
    profile (map-get? tier-benefits (get current-tier profile))
    none)
)

(define-read-only (get-donation-record (donor principal) (donation-number uint))
  (map-get? donation-history { donor: donor, donation-number: donation-number })
)

(define-read-only (get-total-rewards-issued)
  (var-get total-rewards-issued)
)

(define-read-only (get-achievement (achievement-id uint))
  (map-get? achievements achievement-id)
)
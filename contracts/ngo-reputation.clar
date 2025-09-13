(define-map ngo-reputation
  principal
  {
    total-projects: uint,
    completed-projects: uint,
    total-milestones: uint,
    completed-milestones: uint,
    total-funds-managed: uint,
    reputation-score: uint,
    credibility-tier: (string-ascii 20),
    last-updated: uint
  }
)

(define-read-only (get-credibility-tier (score uint))
  (if (>= score u90) "platinum"
    (if (>= score u75) "gold"
      (if (>= score u60) "silver"
        (if (>= score u45) "bronze" "unrated"))))
)

(define-read-only (calculate-reputation-score-values (projects uint) (completed uint) (milestones uint) (m-completed uint) (funds uint))
  (let (
    (completion-rate (if (is-eq projects u0) u0 (/ (* completed u100) projects)))
    (milestone-rate (if (is-eq milestones u0) u0 (/ (* m-completed u100) milestones)))
    (fund-bonus (if (> funds u1000000) u10 u0))
  )
  (+ (+ (/ completion-rate u2) (/ milestone-rate u2)) fund-bonus))
)

(define-public (update-ngo-reputation (ngo principal) (project-count uint) (completed-count uint) (milestone-total uint) (milestone-completed uint) (fund-total uint))
  (let (
    (new-score (calculate-reputation-score-values project-count completed-count milestone-total milestone-completed fund-total))
  )
  (begin
    (map-set ngo-reputation ngo {
      total-projects: project-count,
      completed-projects: completed-count,
      total-milestones: milestone-total,
      completed-milestones: milestone-completed,
      total-funds-managed: fund-total,
      reputation-score: new-score,
      credibility-tier: (get-credibility-tier new-score),
      last-updated: stacks-block-height
    })
    (ok true)
  ))
)

(define-read-only (get-ngo-reputation (ngo principal))
  (map-get? ngo-reputation ngo)
)

(define-read-only (get-ngo-credibility-summary (ngo principal))
  (match (map-get? ngo-reputation ngo)
    reputation (ok {
      score: (get reputation-score reputation),
      tier: (get credibility-tier reputation),
      projects-completed: (get completed-projects reputation),
      milestone-success-rate: (if (is-eq (get total-milestones reputation) u0) u0
        (/ (* (get completed-milestones reputation) u100) (get total-milestones reputation)))
    })
    (err u101)
  )
)

(define-read-only (get-ngo-project-count (ngo principal))
  (fold count-ngo-projects (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) { ngo: ngo, count: u0 })
)

(define-read-only (count-ngo-projects (project-id uint) (acc { ngo: principal, count: uint }))
  (match (contract-call? .On-Chain-Budget-Tracker get-project project-id)
    project-data (if (is-eq (get ngo-address project-data) (get ngo acc))
      (merge acc { count: (+ (get count acc) u1) }) acc) acc)
)

(define-read-only (is-ngo-credible (ngo principal))
  (match (map-get? ngo-reputation ngo)
    reputation (>= (get reputation-score reputation) u60)
    false)
)

(define-map project-analytics
  uint
  {
    funding-efficiency: uint,
    milestone-completion-rate: uint,
    spending-efficiency: uint,
    total-milestones: uint,
    completed-milestones: uint,
    last-updated: uint
  }
)

(define-read-only (calculate-percentage (numerator uint) (denominator uint))
  (if (is-eq denominator u0)
    u0
    (/ (* numerator u100) denominator)
  )
)

(define-read-only (get-milestone-count (project-id uint))
  (let ((milestone-id u1))
    (fold count-milestones 
      (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20)
      { project-id: project-id, count: u0 }
    )
  )
)

(define-read-only (count-milestones (milestone-id uint) (acc { project-id: uint, count: uint }))
  (match (contract-call? .On-Chain-Budget-Tracker get-milestone milestone-id)
    milestone-data 
      (if (is-eq (get project-id milestone-data) (get project-id acc))
        (merge acc { count: (+ (get count acc) u1) })
        acc
      )
    acc
  )
)

(define-read-only (get-completed-milestone-count (project-id uint))
  (let ((milestone-id u1))
    (fold count-completed-milestones 
      (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20)
      { project-id: project-id, count: u0 }
    )
  )
)

(define-read-only (count-completed-milestones (milestone-id uint) (acc { project-id: uint, count: uint }))
  (match (contract-call? .On-Chain-Budget-Tracker get-milestone milestone-id)
    milestone-data 
      (if (and 
            (is-eq (get project-id milestone-data) (get project-id acc))
            (is-eq (get status milestone-data) "completed")
          )
        (merge acc { count: (+ (get count acc) u1) })
        acc
      )
    acc
  )
)

(define-public (update-project-analytics (project-id uint))
  (match (contract-call? .On-Chain-Budget-Tracker get-project project-id)
    project-data
      (let (
        (total-milestones (get count (get-milestone-count project-id)))
        (completed-milestones (get count (get-completed-milestone-count project-id)))
        (funding-efficiency (calculate-percentage (get allocated-funds project-data) (get total-budget project-data)))
        (milestone-completion-rate (calculate-percentage completed-milestones total-milestones))
        (spending-efficiency (calculate-percentage (get spent-funds project-data) (get allocated-funds project-data)))
      )
      (begin
        (map-set project-analytics project-id {
          funding-efficiency: funding-efficiency,
          milestone-completion-rate: milestone-completion-rate,
          spending-efficiency: spending-efficiency,
          total-milestones: total-milestones,
          completed-milestones: completed-milestones,
          last-updated: stacks-block-height
        })
        (ok true)
      ))
    (err u101)
  )
)

(define-read-only (get-project-analytics (project-id uint))
  (map-get? project-analytics project-id)
)

(define-read-only (get-project-health-score (project-id uint))
  (match (map-get? project-analytics project-id)
    analytics
      (let ((average-score (/ (+ (+ (get funding-efficiency analytics) (get milestone-completion-rate analytics)) (get spending-efficiency analytics)) u3)))
        (ok average-score)
      )
    (err u101)
  )
)

(define-read-only (get-project-performance-summary (project-id uint))
  (match (map-get? project-analytics project-id)
    analytics
      (ok {
        funding-efficiency: (get funding-efficiency analytics),
        milestone-completion-rate: (get milestone-completion-rate analytics),
        spending-efficiency: (get spending-efficiency analytics),
        health-score: (unwrap-panic (get-project-health-score project-id)),
        milestones-completed: (get completed-milestones analytics),
        total-milestones: (get total-milestones analytics),
        last-updated: (get last-updated analytics)
      })
    (err u101)
  )
)

;; goal-to-task-mapper.clar
;; Breaks quarterly goals into weekly top-3 tasks

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-priority (err u103))
(define-constant err-max-tasks-reached (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-invalid-timeframe (err u107))

(define-constant max-tasks-per-goal u10)
(define-constant max-weekly-tasks u3)

;; Data Variables
(define-data-var goal-counter uint u0)
(define-data-var task-counter uint u0)

;; Data Maps

;; Goals map: stores quarterly goals
(define-map goals
  { goal-id: uint }
  {
    owner: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    quarter: uint,
    year: uint,
    status: (string-ascii 20),
    created-at: uint,
    completed-at: (optional uint)
  }
)

;; Tasks map: stores weekly tasks derived from goals
(define-map tasks
  { task-id: uint }
  {
    goal-id: uint,
    owner: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    week-number: uint,
    priority: uint,
    status: (string-ascii 20),
    estimated-hours: uint,
    created-at: uint,
    completed-at: (optional uint)
  }
)

;; Goal task counter: tracks number of tasks per goal
(define-map goal-task-count
  { goal-id: uint }
  { count: uint }
)

;; Weekly task counter: tracks tasks per week per user
(define-map weekly-task-count
  { owner: principal, week-number: uint }
  { count: uint }
)

;; User goals: tracks goal IDs per user
(define-map user-goals
  { owner: principal, index: uint }
  { goal-id: uint }
)

(define-map user-goal-count
  { owner: principal }
  { count: uint }
)

;; Read-only functions

(define-read-only (get-goal (goal-id uint))
  (map-get? goals { goal-id: goal-id })
)

(define-read-only (get-task (task-id uint))
  (map-get? tasks { task-id: task-id })
)

(define-read-only (get-goal-task-count (goal-id uint))
  (default-to { count: u0 }
    (map-get? goal-task-count { goal-id: goal-id }))
)

(define-read-only (get-weekly-task-count (owner principal) (week-number uint))
  (default-to { count: u0 }
    (map-get? weekly-task-count { owner: owner, week-number: week-number }))
)

(define-read-only (get-user-goal-count (owner principal))
  (default-to { count: u0 }
    (map-get? user-goal-count { owner: owner }))
)

(define-read-only (get-current-goal-id)
  (var-get goal-counter)
)

(define-read-only (get-current-task-id)
  (var-get task-counter)
)

;; Public functions

;; Create a new quarterly goal
(define-public (create-goal (title (string-ascii 100)) 
                            (description (string-ascii 500))
                            (quarter uint)
                            (year uint))
  (let
    (
      (new-goal-id (+ (var-get goal-counter) u1))
      (user-count (get count (get-user-goal-count tx-sender)))
    )
    ;; Validate inputs
    (asserts! (and (>= quarter u1) (<= quarter u4)) err-invalid-timeframe)
    (asserts! (>= year u2024) err-invalid-timeframe)
    
    ;; Create goal
    (map-set goals
      { goal-id: new-goal-id }
      {
        owner: tx-sender,
        title: title,
        description: description,
        quarter: quarter,
        year: year,
        status: "active",
        created-at: stacks-block-height,
        completed-at: none
      }
    )
    
    ;; Initialize task counter for this goal
    (map-set goal-task-count
      { goal-id: new-goal-id }
      { count: u0 }
    )
    
    ;; Add to user's goal list
    (map-set user-goals
      { owner: tx-sender, index: user-count }
      { goal-id: new-goal-id }
    )
    
    ;; Update user goal count
    (map-set user-goal-count
      { owner: tx-sender }
      { count: (+ user-count u1) }
    )
    
    ;; Update global counter
    (var-set goal-counter new-goal-id)
    
    (ok new-goal-id)
  )
)

;; Create a task from a goal
(define-public (create-task (goal-id uint)
                           (title (string-ascii 100))
                           (description (string-ascii 500))
                           (week-number uint)
                           (priority uint)
                           (estimated-hours uint))
  (let
    (
      (goal (unwrap! (get-goal goal-id) err-not-found))
      (new-task-id (+ (var-get task-counter) u1))
      (current-task-count (get count (get-goal-task-count goal-id)))
      (weekly-count (get count (get-weekly-task-count tx-sender week-number)))
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner goal) tx-sender) err-unauthorized)
    
    ;; Validate constraints
    (asserts! (< current-task-count max-tasks-per-goal) err-max-tasks-reached)
    (asserts! (< weekly-count max-weekly-tasks) err-max-tasks-reached)
    (asserts! (and (>= priority u1) (<= priority u3)) err-invalid-priority)
    (asserts! (and (>= week-number u1) (<= week-number u52)) err-invalid-timeframe)
    
    ;; Create task
    (map-set tasks
      { task-id: new-task-id }
      {
        goal-id: goal-id,
        owner: tx-sender,
        title: title,
        description: description,
        week-number: week-number,
        priority: priority,
        status: "pending",
        estimated-hours: estimated-hours,
        created-at: stacks-block-height,
        completed-at: none
      }
    )
    
    ;; Update counters
    (map-set goal-task-count
      { goal-id: goal-id }
      { count: (+ current-task-count u1) }
    )
    
    (map-set weekly-task-count
      { owner: tx-sender, week-number: week-number }
      { count: (+ weekly-count u1) }
    )
    
    ;; Update global counter
    (var-set task-counter new-task-id)
    
    (ok new-task-id)
  )
)

;; Complete a task
(define-public (complete-task (task-id uint))
  (let
    (
      (task (unwrap! (get-task task-id) err-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner task) tx-sender) err-unauthorized)
    
    ;; Update task status
    (map-set tasks
      { task-id: task-id }
      (merge task {
        status: "completed",
        completed-at: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

;; Update task status
(define-public (update-task-status (task-id uint) (new-status (string-ascii 20)))
  (let
    (
      (task (unwrap! (get-task task-id) err-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner task) tx-sender) err-unauthorized)
    
    ;; Validate status
    (asserts! (or (is-eq new-status "pending")
                  (is-eq new-status "in-progress")
                  (is-eq new-status "completed")
                  (is-eq new-status "blocked"))
              err-invalid-status)
    
    ;; Update task
    (map-set tasks
      { task-id: task-id }
      (merge task { status: new-status })
    )
    
    (ok true)
  )
)

;; Complete a goal
(define-public (complete-goal (goal-id uint))
  (let
    (
      (goal (unwrap! (get-goal goal-id) err-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner goal) tx-sender) err-unauthorized)
    
    ;; Update goal status
    (map-set goals
      { goal-id: goal-id }
      (merge goal {
        status: "completed",
        completed-at: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

;; Update goal status
(define-public (update-goal-status (goal-id uint) (new-status (string-ascii 20)))
  (let
    (
      (goal (unwrap! (get-goal goal-id) err-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner goal) tx-sender) err-unauthorized)
    
    ;; Validate status
    (asserts! (or (is-eq new-status "active")
                  (is-eq new-status "completed")
                  (is-eq new-status "archived"))
              err-invalid-status)
    
    ;; Update goal
    (map-set goals
      { goal-id: goal-id }
      (merge goal { status: new-status })
    )
    
    (ok true)
  )
)

;; title: goal-to-task-mapper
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


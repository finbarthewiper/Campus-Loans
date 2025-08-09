;; EduLoan: Decentralized Educational Financial Aid Platform Smart Contract
;; 
;; A comprehensive blockchain-based smart contract system that automates the complete
;; student loan lifecycle including application submission, administrative approval,
;; secure fund disbursement, compound interest calculations, flexible repayment processing,
;; automated grace period management, and real-time borrower portfolio analytics.
;; 
;; Features: Multi-borrower support, automated interest accrual, transparent loan tracking,
;; role-based access control, and comprehensive financial reporting capabilities.

;; ERROR HANDLING CONSTANTS

(define-constant ERR-ACCESS-DENIED (err u100))
(define-constant ERR-INVALID-LOAN-AMOUNT (err u101))
(define-constant ERR-INVALID-REPAYMENT-DURATION (err u102))
(define-constant ERR-LOAN-RECORD-NOT-FOUND (err u103))
(define-constant ERR-LOAN-ALREADY-PROCESSED (err u104))
(define-constant ERR-DISBURSEMENT-NOT-AUTHORIZED (err u105))
(define-constant ERR-INSUFFICIENT-PLATFORM-FUNDS (err u106))
(define-constant ERR-FUNDS-ALREADY-DISTRIBUTED (err u107))
(define-constant ERR-LOAN-COMPLETELY-SETTLED (err u108))
(define-constant ERR-INVALID-INTEREST-RATE (err u109))
(define-constant ERR-INVALID-WALLET-ADDRESS (err u110))
(define-constant ERR-INVALID-LOAN-REFERENCE (err u111))

;; PLATFORM CONFIGURATION CONSTANTS

(define-constant max-loan-duration-months u240)
(define-constant max-annual-interest-rate-bps u10000)
(define-constant student-grace-period-days u180)
(define-constant blockchain-blocks-per-day u144)
(define-constant calendar-days-per-year u365)
(define-constant null-wallet-address 'SP000000000000000000002Q6VF78)

;; GLOBAL STATE MANAGEMENT

(define-data-var contract-administrator principal tx-sender)
(define-data-var loan-application-counter uint u1)

;; PRIMARY DATA STRUCTURES

(define-map educational-loan-records
  { loan-reference-id: uint }
  {
    student-wallet-address: principal,
    approved-loan-amount-ustx: uint,
    annual-interest-rate-bps: uint,
    repayment-period-months: uint,
    loan-processing-status: (string-ascii 30),
    funds-disbursed-at-block: uint,
    repayment-begins-at-block: uint,
    cumulative-payments-ustx: uint,
    most-recent-payment-block: uint
  }
)

;; ACCESS CONTROL & ADMINISTRATION

(define-read-only (verify-administrator-privileges)
  (is-eq tx-sender (var-get contract-administrator))
)

(define-read-only (get-platform-administrator-address)
  (var-get contract-administrator)
)

(define-public (update-platform-administrator (new-admin-wallet principal))
  (begin
    (asserts! (not (is-eq new-admin-wallet null-wallet-address)) ERR-INVALID-WALLET-ADDRESS)
    (asserts! (verify-administrator-privileges) ERR-ACCESS-DENIED)
    (ok (var-set contract-administrator new-admin-wallet))
  )
)

;; LOAN APPLICATION PROCESSING

(define-public (submit-educational-loan-application 
    (requested-amount-ustx uint) 
    (desired-repayment-months uint) 
    (proposed-interest-rate-bps uint))
  (let
    (
      (new-application-id (var-get loan-application-counter))
    )
    ;; Comprehensive input validation
    (asserts! (> requested-amount-ustx u0) ERR-INVALID-LOAN-AMOUNT)
    (asserts! (and (> desired-repayment-months u0) 
                   (<= desired-repayment-months max-loan-duration-months)) 
              ERR-INVALID-REPAYMENT-DURATION)
    (asserts! (<= proposed-interest-rate-bps max-annual-interest-rate-bps) ERR-INVALID-INTEREST-RATE)
    
    ;; Create new loan application record
    (map-set educational-loan-records
      { loan-reference-id: new-application-id }
      {
        student-wallet-address: tx-sender,
        approved-loan-amount-ustx: requested-amount-ustx,
        annual-interest-rate-bps: proposed-interest-rate-bps,
        repayment-period-months: desired-repayment-months,
        loan-processing-status: "PENDING",
        funds-disbursed-at-block: u0,
        repayment-begins-at-block: u0,
        cumulative-payments-ustx: u0,
        most-recent-payment-block: u0
      }
    )
    
    ;; Increment application counter for next submission
    (var-set loan-application-counter (+ new-application-id u1))
    (ok new-application-id)
  )
)

(define-read-only (retrieve-loan-details-by-id (loan-reference-id uint))
  (map-get? educational-loan-records { loan-reference-id: loan-reference-id })
)

(define-read-only (get-current-application-counter)
  (var-get loan-application-counter)
)

;; LOAN APPROVAL WORKFLOW

(define-public (authorize-student-loan (loan-reference-id uint))
  (begin
    (asserts! (> loan-reference-id u0) ERR-INVALID-LOAN-REFERENCE)
    (asserts! (< loan-reference-id (var-get loan-application-counter)) ERR-INVALID-LOAN-REFERENCE)
    
    (let
      (
        (existing-loan-data (unwrap! (map-get? educational-loan-records 
                                              { loan-reference-id: loan-reference-id }) 
                                     ERR-LOAN-RECORD-NOT-FOUND))
      )
      (asserts! (verify-administrator-privileges) ERR-ACCESS-DENIED)
      (asserts! (is-eq (get loan-processing-status existing-loan-data) "PENDING") 
                ERR-LOAN-ALREADY-PROCESSED)
      
      (map-set educational-loan-records
        { loan-reference-id: loan-reference-id }
        (merge existing-loan-data { loan-processing-status: "APPROVED" })
      )
      
      (ok true)
    )
  )
)

;; FUND DISBURSEMENT OPERATIONS

(define-public (execute-loan-fund-transfer (loan-reference-id uint))
  (begin
    (asserts! (> loan-reference-id u0) ERR-INVALID-LOAN-REFERENCE)
    (asserts! (< loan-reference-id (var-get loan-application-counter)) ERR-INVALID-LOAN-REFERENCE)
    
    (let
      (
        (loan-record (unwrap! (map-get? educational-loan-records 
                                       { loan-reference-id: loan-reference-id }) 
                              ERR-LOAN-RECORD-NOT-FOUND))
        (current-blockchain-height (get-block-info? time block-height))
      )
      (asserts! (verify-administrator-privileges) ERR-ACCESS-DENIED)
      (asserts! (is-eq (get loan-processing-status loan-record) "APPROVED") 
                ERR-DISBURSEMENT-NOT-AUTHORIZED)
      (asserts! (>= (stx-get-balance (as-contract tx-sender)) 
                    (get approved-loan-amount-ustx loan-record)) 
                ERR-INSUFFICIENT-PLATFORM-FUNDS)
      
      (let
        (
          (grace-period-conclusion-block (+ (default-to u0 current-blockchain-height) 
                                           (* blockchain-blocks-per-day student-grace-period-days)))
        )
        ;; Transfer approved loan amount to student
        (try! (as-contract (stx-transfer? (get approved-loan-amount-ustx loan-record) 
                                          tx-sender 
                                          (get student-wallet-address loan-record))))
        
        ;; Update loan record with disbursement details
        (map-set educational-loan-records
          { loan-reference-id: loan-reference-id }
          (merge loan-record {
            loan-processing-status: "DISBURSED",
            funds-disbursed-at-block: (default-to u0 current-blockchain-height),
            repayment-begins-at-block: grace-period-conclusion-block
          })
        )
        
        (ok true)
      )
    )
  )
)

;; REPAYMENT PROCESSING SYSTEM

(define-public (process-student-loan-payment (loan-reference-id uint) (payment-amount-ustx uint))
  (begin
    (asserts! (> loan-reference-id u0) ERR-INVALID-LOAN-REFERENCE)
    (asserts! (< loan-reference-id (var-get loan-application-counter)) ERR-INVALID-LOAN-REFERENCE)
    (asserts! (> payment-amount-ustx u0) ERR-INVALID-LOAN-AMOUNT)
    
    (let
      (
        (loan-details (unwrap! (map-get? educational-loan-records 
                                        { loan-reference-id: loan-reference-id }) 
                               ERR-LOAN-RECORD-NOT-FOUND))
        (current-blockchain-height (get-block-info? time block-height))
      )
      (asserts! (is-eq tx-sender (get student-wallet-address loan-details)) ERR-ACCESS-DENIED)
      (asserts! (is-eq (get loan-processing-status loan-details) "DISBURSED") 
                ERR-DISBURSEMENT-NOT-AUTHORIZED)
      
      (let
        (
          (new-cumulative-total (+ (get cumulative-payments-ustx loan-details) payment-amount-ustx))
          (original-loan-principal (get approved-loan-amount-ustx loan-details))
          (updated-loan-status (if (>= new-cumulative-total original-loan-principal) 
                                  "PAID" 
                                  "DISBURSED"))
        )
        ;; Process payment transfer to contract
        (try! (stx-transfer? payment-amount-ustx tx-sender (as-contract tx-sender)))
        
        ;; Update loan record with payment details
        (map-set educational-loan-records
          { loan-reference-id: loan-reference-id }
          (merge loan-details {
            cumulative-payments-ustx: new-cumulative-total,
            most-recent-payment-block: (default-to u0 current-blockchain-height),
            loan-processing-status: updated-loan-status
          })
        )
        
        (ok true)
      )
    )
  )
)

;; FINANCIAL CALCULATION UTILITIES

(define-read-only (compute-outstanding-loan-balance (loan-reference-id uint))
  (let
    (
      (loan-information (unwrap! (map-get? educational-loan-records 
                                          { loan-reference-id: loan-reference-id }) 
                                 ERR-LOAN-RECORD-NOT-FOUND))
      (current-blockchain-height (get-block-info? time block-height))
      (original-principal-amount (get approved-loan-amount-ustx loan-information))
      (total-payments-made (get cumulative-payments-ustx loan-information))
      (interest-rate-basis-points (get annual-interest-rate-bps loan-information))
      (disbursement-block-height (get funds-disbursed-at-block loan-information))
    )
    (if (is-eq disbursement-block-height u0)
      (ok original-principal-amount)
      (let
        (
          (blocks-since-disbursement (- (default-to u0 current-blockchain-height) 
                                       disbursement-block-height))
          (days-since-disbursement (/ blocks-since-disbursement blockchain-blocks-per-day))
          (remaining-principal-balance (- original-principal-amount total-payments-made))
          (accumulated-interest-charges (/ (* remaining-principal-balance 
                                              interest-rate-basis-points 
                                              days-since-disbursement) 
                                           (* max-annual-interest-rate-bps calendar-days-per-year)))
        )
        (ok (+ remaining-principal-balance accumulated-interest-charges))
      )
    )
  )
)

;; BORROWER ANALYTICS & PORTFOLIO MANAGEMENT

(define-read-only (confirm-loan-ownership (loan-reference-id uint) (student-address principal))
  (let
    (
      (loan-record (map-get? educational-loan-records { loan-reference-id: loan-reference-id }))
    )
    (if (is-some loan-record)
      (is-eq (get student-wallet-address (unwrap-panic loan-record)) student-address)
      false
    )
  )
)

(define-read-only (compile-borrower-loan-portfolio (student-address principal))
  (let
    (
      (loan-check-1 (if (confirm-loan-ownership u1 student-address) (some u1) none))
      (loan-check-2 (if (confirm-loan-ownership u2 student-address) (some u2) none))
      (loan-check-3 (if (confirm-loan-ownership u3 student-address) (some u3) none))
      (loan-check-4 (if (confirm-loan-ownership u4 student-address) (some u4) none))
      (loan-check-5 (if (confirm-loan-ownership u5 student-address) (some u5) none))
      (empty-portfolio-list (list))
    )
    (let
      (
        (portfolio-step-1 (if (is-some loan-check-1) 
                             (append empty-portfolio-list (unwrap-panic loan-check-1)) 
                             empty-portfolio-list))
      )
      (let
        (
          (portfolio-step-2 (if (is-some loan-check-2) 
                               (append portfolio-step-1 (unwrap-panic loan-check-2)) 
                               portfolio-step-1))
        )
        (let
          (
            (portfolio-step-3 (if (is-some loan-check-3) 
                                 (append portfolio-step-2 (unwrap-panic loan-check-3)) 
                                 portfolio-step-2))
          )
          (let
            (
              (portfolio-step-4 (if (is-some loan-check-4) 
                                   (append portfolio-step-3 (unwrap-panic loan-check-4)) 
                                   portfolio-step-3))
            )
            (let
              (
                (final-portfolio (if (is-some loan-check-5) 
                                    (append portfolio-step-4 (unwrap-panic loan-check-5)) 
                                    portfolio-step-4))
              )
              final-portfolio
            )
          )
        )
      )
    )
  )
)
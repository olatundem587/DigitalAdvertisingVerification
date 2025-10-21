;; Fraud Detector Contract
;; Detects and prevents various forms of digital advertising fraud
;; Provides comprehensive ad verification and brand safety

;; Error constants
(define-constant ERR-NOT-FOUND (err u100))
(define-constant ERR-UNAUTHORIZED (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-CAMPAIGN (err u103))
(define-constant ERR-INVALID-PUBLISHER (err u104))
(define-constant ERR-FRAUD-DETECTED (err u105))
(define-constant ERR-INSUFFICIENT-BALANCE (err u106))
(define-constant ERR-CAMPAIGN-ENDED (err u107))

;; Constants
(define-constant FRAUD-THRESHOLD u75)
(define-constant MAX-CLICK-RATE u10)
(define-constant MIN-VIEW-TIME u3)

;; Data variables
(define-data-var next-campaign-id uint u1)
(define-data-var next-ad-id uint u1)
(define-data-var contract-owner principal tx-sender)
(define-data-var total-fraud-detected uint u0)

;; Campaign information
(define-map campaigns
  { campaign-id: uint }
  {
    advertiser: principal,
    name: (string-ascii 100),
    budget: uint,
    remaining-budget: uint,
    target-audience: (string-ascii 200),
    start-time: uint,
    end-time: uint,
    is-active: bool,
    fraud-score: uint,
    total-impressions: uint,
    total-clicks: uint,
    verified-impressions: uint,
    verified-clicks: uint
  }
)

;; Publisher verification
(define-map publishers
  { publisher: principal }
  {
    name: (string-ascii 100),
    domain: (string-ascii 200),
    is-verified: bool,
    reputation-score: uint,
    total-ads-served: uint,
    fraud-incidents: uint,
    registration-time: uint,
    category: (string-ascii 50)
  }
)

;; Ad placement tracking
(define-map ad-placements
  { ad-id: uint }
  {
    campaign-id: uint,
    publisher: principal,
    placement-url: (string-ascii 300),
    ad-content: (string-ascii 500),
    placement-time: uint,
    impressions: uint,
    clicks: uint,
    view-time: uint,
    fraud-score: uint,
    is-verified: bool,
    brand-safe: bool
  }
)

;; Fraud detection events
(define-map fraud-events
  { event-id: uint }
  {
    campaign-id: uint,
    ad-id: uint,
    publisher: principal,
    fraud-type: (string-ascii 50),
    severity: (string-ascii 20),
    description: (string-ascii 300),
    detected-time: uint,
    action-taken: (string-ascii 100)
  }
)

;; Traffic validation data
(define-map traffic-analysis
  { analysis-id: uint }
  {
    ad-id: uint,
    ip-address: (string-ascii 50),
    user-agent: (string-ascii 200),
    click-pattern: (string-ascii 100),
    session-duration: uint,
    page-views: uint,
    is-bot: bool,
    risk-score: uint,
    timestamp: uint
  }
)

;; Event counters
(define-data-var next-event-id uint u1)
(define-data-var next-analysis-id uint u1)

;; Authorized verifiers
(define-map authorized-verifiers
  { verifier: principal }
  { authorized: bool, specialization: (string-ascii 50) }
)

;; Public function to create advertising campaign
(define-public (create-campaign
  (name (string-ascii 100))
  (budget uint)
  (target-audience (string-ascii 200))
  (duration uint))
  (let
    (
      (campaign-id (var-get next-campaign-id))
      (current-time stacks-block-height)
    )
    (map-set campaigns
      { campaign-id: campaign-id }
      {
        advertiser: tx-sender,
        name: name,
        budget: budget,
        remaining-budget: budget,
        target-audience: target-audience,
        start-time: current-time,
        end-time: (+ current-time duration),
        is-active: true,
        fraud-score: u0,
        total-impressions: u0,
        total-clicks: u0,
        verified-impressions: u0,
        verified-clicks: u0
      }
    )
    (var-set next-campaign-id (+ campaign-id u1))
    (ok campaign-id)
  )
)

;; Public function to register publisher
(define-public (register-publisher
  (name (string-ascii 100))
  (domain (string-ascii 200))
  (category (string-ascii 50)))
  (let
    (
      (current-time stacks-block-height)
    )
    (asserts! (is-none (map-get? publishers { publisher: tx-sender })) ERR-ALREADY-EXISTS)
    (map-set publishers
      { publisher: tx-sender }
      {
        name: name,
        domain: domain,
        is-verified: false,
        reputation-score: u50,
        total-ads-served: u0,
        fraud-incidents: u0,
        registration-time: current-time,
        category: category
      }
    )
    (ok true)
  )
)

;; Public function to place ad
(define-public (place-ad
  (campaign-id uint)
  (placement-url (string-ascii 300))
  (ad-content (string-ascii 500)))
  (let
    (
      (ad-id (var-get next-ad-id))
      (current-time stacks-block-height)
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR-INVALID-CAMPAIGN))
      (publisher-info (unwrap! (map-get? publishers { publisher: tx-sender }) ERR-INVALID-PUBLISHER))
    )
    (asserts! (get is-active campaign) ERR-CAMPAIGN-ENDED)
    (asserts! (get is-verified publisher-info) ERR-UNAUTHORIZED)
    (map-set ad-placements
      { ad-id: ad-id }
      {
        campaign-id: campaign-id,
        publisher: tx-sender,
        placement-url: placement-url,
        ad-content: ad-content,
        placement-time: current-time,
        impressions: u0,
        clicks: u0,
        view-time: u0,
        fraud-score: u0,
        is-verified: true,
        brand-safe: true
      }
    )
    (var-set next-ad-id (+ ad-id u1))
    (ok ad-id)
  )
)

;; Public function to record impression
(define-public (record-impression
  (ad-id uint)
  (view-time uint))
  (let
    (
      (ad (unwrap! (map-get? ad-placements { ad-id: ad-id }) ERR-NOT-FOUND))
      (campaign-id (get campaign-id ad))
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR-INVALID-CAMPAIGN))
    )
    (asserts! (is-eq tx-sender (get publisher ad)) ERR-UNAUTHORIZED)
    (map-set ad-placements
      { ad-id: ad-id }
      (merge ad {
        impressions: (+ (get impressions ad) u1),
        view-time: (+ (get view-time ad) view-time)
      })
    )
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign {
        total-impressions: (+ (get total-impressions campaign) u1)
      })
    )
    (ok true)
  )
)

;; Public function to record click
(define-public (record-click
  (ad-id uint)
  (ip-address (string-ascii 50))
  (user-agent (string-ascii 200)))
  (let
    (
      (ad (unwrap! (map-get? ad-placements { ad-id: ad-id }) ERR-NOT-FOUND))
      (campaign-id (get campaign-id ad))
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR-INVALID-CAMPAIGN))
      (click-rate (* (+ (get clicks ad) u1) u100))
      (impression-rate (if (> (get impressions ad) u0) (get impressions ad) u1))
    )
    (asserts! (is-eq tx-sender (get publisher ad)) ERR-UNAUTHORIZED)
    ;; Check for suspicious click rate
    (asserts! (<= (/ click-rate impression-rate) MAX-CLICK-RATE) ERR-FRAUD-DETECTED)
    
    (map-set ad-placements
      { ad-id: ad-id }
      (merge ad {
        clicks: (+ (get clicks ad) u1)
      })
    )
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign {
        total-clicks: (+ (get total-clicks campaign) u1)
      })
    )
    (let
      ((analysis-result (analyze-traffic ad-id ip-address user-agent)))
      (ok true)
    )
  )
)

;; Public function to detect fraud
(define-public (detect-fraud
  (ad-id uint)
  (fraud-type (string-ascii 50))
  (severity (string-ascii 20)))
  (let
    (
      (event-id (var-get next-event-id))
      (current-time stacks-block-height)
      (ad (unwrap! (map-get? ad-placements { ad-id: ad-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-some (map-get? authorized-verifiers { verifier: tx-sender })) ERR-UNAUTHORIZED)
    (map-set fraud-events
      { event-id: event-id }
      {
        campaign-id: (get campaign-id ad),
        ad-id: ad-id,
        publisher: (get publisher ad),
        fraud-type: fraud-type,
        severity: severity,
        description: "Automated fraud detection",
        detected-time: current-time,
        action-taken: "Ad suspended"
      }
    )
    (var-set next-event-id (+ event-id u1))
    (var-set total-fraud-detected (+ (var-get total-fraud-detected) u1))
    ;; Suspend ad placement
    (map-set ad-placements
      { ad-id: ad-id }
      (merge ad { is-verified: false })
    )
    (ok event-id)
  )
)

;; Public function to verify publisher
(define-public (verify-publisher (publisher principal))
  (let
    (
      (publisher-info (unwrap! (map-get? publishers { publisher: publisher }) ERR-INVALID-PUBLISHER))
    )
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (map-set publishers
      { publisher: publisher }
      (merge publisher-info { is-verified: true, reputation-score: u80 })
    )
    (ok true)
  )
)

;; Private function to analyze traffic
(define-private (analyze-traffic
  (ad-id uint)
  (ip-address (string-ascii 50))
  (user-agent (string-ascii 200)))
  (let
    (
      (analysis-id (var-get next-analysis-id))
      (current-time stacks-block-height)
      ;; Simple bot detection based on user-agent
      (is-bot (is-suspicious-user-agent user-agent))
      (risk-score (if is-bot u90 u10))
    )
    (map-set traffic-analysis
      { analysis-id: analysis-id }
      {
        ad-id: ad-id,
        ip-address: ip-address,
        user-agent: user-agent,
        click-pattern: "normal",
        session-duration: u0,
        page-views: u1,
        is-bot: is-bot,
        risk-score: risk-score,
        timestamp: current-time
      }
    )
    (var-set next-analysis-id (+ analysis-id u1))
    (ok analysis-id)
  )
)

;; Private function for basic bot detection
(define-private (is-suspicious-user-agent (user-agent (string-ascii 200)))
  ;; Simplified bot detection - in real implementation would be more sophisticated
  (or
    (is-eq user-agent "bot")
    (is-eq user-agent "crawler")
    (is-eq user-agent "spider")
  )
)

;; Read-only function to get campaign info
(define-read-only (get-campaign (campaign-id uint))
  (map-get? campaigns { campaign-id: campaign-id })
)

;; Read-only function to get publisher info
(define-read-only (get-publisher (publisher principal))
  (map-get? publishers { publisher: publisher })
)

;; Read-only function to get ad placement
(define-read-only (get-ad-placement (ad-id uint))
  (map-get? ad-placements { ad-id: ad-id })
)

;; Read-only function to get fraud event
(define-read-only (get-fraud-event (event-id uint))
  (map-get? fraud-events { event-id: event-id })
)

;; Read-only function to get traffic analysis
(define-read-only (get-traffic-analysis (analysis-id uint))
  (map-get? traffic-analysis { analysis-id: analysis-id })
)

;; Read-only function to check if publisher is verified
(define-read-only (is-publisher-verified (publisher principal))
  (let
    (
      (publisher-info (unwrap! (map-get? publishers { publisher: publisher }) ERR-INVALID-PUBLISHER))
    )
    (ok (get is-verified publisher-info))
  )
)

;; Read-only function to get total fraud detected
(define-read-only (get-total-fraud-detected)
  (ok (var-get total-fraud-detected))
)

;; Read-only function to get next campaign ID
(define-read-only (get-next-campaign-id)
  (ok (var-get next-campaign-id))
)

;; Read-only function to get contract owner
(define-read-only (get-contract-owner)
  (ok (var-get contract-owner))
)

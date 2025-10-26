# ArtCollective - Decentralized Artist Support & NFT Marketplace

A Clarity smart contract for managing a decentralized art gallery with NFT sales, collector rewards, referral system, and featured artist opportunities.

## Overview

ArtCollective is a blockchain-based art marketplace that enables artists to sell their work as NFTs while providing collectors with patronage credits, referral bonuses, and exclusive benefits. The platform includes a curator-managed gallery system with dynamic pricing and collector incentives.

## Features

### Core Functionality
- **NFT Artwork Sales**: Purchase digital artworks with STX tokens
- **Patronage Credits**: Earn fungible tokens for each purchase (1:1 ratio with STX spent)
- **Masterpiece Bonus**: Special rewards for collectors who reach spending thresholds
- **Gallery Management**: Curator-controlled pricing and gallery status
- **Exhibition Tracking**: Monitor collector visits and engagement over time

### New Enhanced Features
1. **Referral System**: Earn bonuses by referring new collectors (50,000 credits per referral)
2. **Featured Artist Program**: Artists can spend credits to become featured (1M credits per block)
3. **Batch Purchases**: Buy multiple artworks at once with automatic 10% discount for 5+ pieces

## Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `masterpiece-threshold` | 35 | Multiplier for masterpiece bonus eligibility |
| `patronage-percentage` | 13 | Divisor for bonus credit calculation |
| `exhibition-cycle-blocks` | 2016 | Blocks in an exhibition cycle (~2 weeks) |
| `referral-bonus` | 50,000 | Credits awarded for successful referrals |
| `featured-artist-cost` | 1,000,000 | Credits per block to be featured |

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u900 | ERR-CURATOR-ONLY | Only curator can perform this action |
| u901 | ERR-BID-TOO-LOW | Price below minimum listing price |
| u902 | ERR-OPERATION-INVALID | Invalid operation parameters |
| u903 | ERR-MASTERPIECE-BONUS-TAKEN | Bonus already claimed |
| u904 | ERR-COLLECTOR-INVALID | Invalid collector data |
| u905 | ERR-GALLERY-CLOSED | Gallery is not accepting purchases |
| u906 | ERR-SALE-FAILED | Sale transaction failed |
| u907 | ERR-COLLECTION-SMALL | Collection doesn't meet threshold |
| u908 | ERR-TOKEN-ISSUE | Problem with token operation |
| u909 | ERR-COLLECTOR-NOT-FOUND | Collector profile not found |
| u910 | ERR-PRICE-ZERO | Price must be greater than zero |
| u911 | ERR-INSUFFICIENT-CREDITS | Not enough patronage credits |
| u912 | ERR-ALREADY-FEATURED | Artist already featured |
| u913 | ERR-NO-REFERRAL-SELF | Cannot refer yourself |

## Public Functions

### For Collectors

#### `purchase-artwork`
```clarity
(purchase-artwork (price uint) (medium (optional (string-ascii 64))))
```
Purchase a single artwork with optional medium specification.
- **Parameters**: 
  - `price`: Amount in microSTX (must be >= listing price)
  - `medium`: Optional art medium (e.g., "oil", "digital", "sculpture")
- **Returns**: `(ok true)` on success
- **Mints**: Patronage credits equal to purchase price

#### `purchase-with-referral`
```clarity
(purchase-with-referral (price uint) (medium (optional (string-ascii 64))) (referrer principal))
```
Purchase artwork while crediting a referrer with bonus credits.
- **Parameters**: Same as `purchase-artwork` plus referrer's principal
- **Bonus**: Referrer receives 50,000 patronage credits
- **Returns**: `(ok true)` on success

#### `batch-purchase-artworks`
```clarity
(batch-purchase-artworks (quantity uint) (price-per-piece uint))
```
Purchase multiple artworks in one transaction with automatic discount.
- **Parameters**: 
  - `quantity`: Number of artworks to purchase
  - `price-per-piece`: Price per individual piece
- **Discount**: 10% off for purchases of 5 or more pieces
- **Returns**: `(ok { quantity, final-price, discount-applied })`

#### `claim-masterpiece-bonus`
```clarity
(claim-masterpiece-bonus)
```
Claim bonus credits after spending 35x the listing price.
- **Eligibility**: `total-spent >= (listing-price * 35)`
- **Bonus**: `total-spent / 13` additional patronage credits
- **One-time**: Can only be claimed once per collector

#### `become-featured-artist`
```clarity
(become-featured-artist (duration-blocks uint))
```
Spend patronage credits to become a featured artist.
- **Cost**: 1,000,000 credits per block of featured time
- **Effect**: Artist gets prominently displayed in the gallery
- **Restriction**: Cannot be featured again until current feature expires

### For Curator Only

#### `adjust-listing-price`
```clarity
(adjust-listing-price (new-price uint))
```
Set a new minimum listing price for artworks.

#### `toggle-gallery-status`
```clarity
(toggle-gallery-status)
```
Open or close the gallery for purchases.

#### `withdraw-sales`
```clarity
(withdraw-sales (amount uint))
```
Withdraw accumulated STX from gallery sales.

## Read-Only Functions

#### `get-collector-info`
```clarity
(get-collector-info (patron principal))
```
Retrieve complete collector profile including:
- Total spent
- Pieces collected
- Last purchase block
- Masterpiece bonus status
- Exhibition visits

#### `get-sale-record`
```clarity
(get-sale-record (id uint))
```
Get details of a specific sale transaction.

#### `get-featured-artist-status`
```clarity
(get-featured-artist-status (artist principal))
```
Check if an artist is currently featured and when their feature expires.

#### `get-referral-stats`
```clarity
(get-referral-stats (user principal))
```
View referral statistics including:
- Who referred them
- Number of referrals made
- Total referral rewards earned

#### `gallery-stats`
```clarity
(gallery-stats)
```
Get overall gallery statistics:
- Total sales volume
- Collector base size
- Current listing price
- Gallery active status
- Total artworks sold

## Data Structures

### Collector Profile
```clarity
{
    total-spent: uint,
    pieces-collected: uint,
    last-purchase-block: uint,
    masterpiece-bonus-claimed: bool,
    exhibition-visits: uint
}
```

### Sales Ledger
```clarity
{
    collector: principal,
    sale-price: uint,
    sold-at: uint,
    artwork-id: uint,
    art-medium: (optional (string-ascii 64))
}
```

### Featured Artists
```clarity
{
    featured-at: uint,
    featured-until: uint,
    total-sales-while-featured: uint
}
```

### Referral Tracker
```clarity
{
    referred-by: (optional principal),
    referrals-made: uint,
    referral-rewards: uint
}
```

## Usage Examples

### Basic Purchase
```clarity
;; Purchase a digital artwork for 3 STX
(contract-call? .artcollective purchase-artwork u3000000 (some "digital"))
```

### Purchase with Referral
```clarity
;; Purchase referred by another collector
(contract-call? .artcollective purchase-with-referral 
    u3000000 
    (some "photography") 
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Batch Purchase with Discount
```clarity
;; Buy 5 pieces and get 10% off
(contract-call? .artcollective batch-purchase-artworks u5 u3000000)
;; Total: 15M microSTX, but only pay 13.5M (10% discount)
```

### Become Featured
```clarity
;; Become featured for 1008 blocks (~1 week)
(contract-call? .artcollective become-featured-artist u1008)
;; Cost: 1,008,000,000 patronage credits
```

### Claim Masterpiece Bonus
```clarity
;; After spending 35x listing price
(contract-call? .artcollective claim-masterpiece-bonus)
```

## Deployment

1. Deploy the contract to Stacks blockchain
2. The deploying address becomes the gallery curator
3. Set initial listing price (default: 2.5 STX)
4. Open gallery for business

## Security Considerations

- **Curator Control**: Only the original deployer has curator privileges
- **No Reentrancy**: All STX transfers use the built-in `stx-transfer?`
- **Credit Burning**: Featured artist credits are burned, not transferred
- **Self-Referral Prevention**: Users cannot refer themselves
- **One-Time Bonuses**: Masterpiece bonus can only be claimed once

## License

This contract is provided as-is for educational and commercial use.

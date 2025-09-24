# TrustBridge Marketplace Ì¥ù

A decentralized escrow system built with Clarity smart contracts that enables secure peer-to-peer transactions with automatic fund release, dispute resolution, and reputation tracking. Perfect for marketplaces, freelance platforms, and any P2P commerce requiring trust and security.

## Overview

TrustBridge Marketplace implements a comprehensive escrow system where buyers and sellers can conduct secure transactions with built-in safeguards. The system features automatic fund management, dispute resolution mechanisms, and a reputation system to build trust in the decentralized marketplace.

## Features

- **Ì¥í Secure Escrow System**: Multi-state workflow with fund protection
- **ÔøΩÔøΩ STX Integration**: Native STX deposits, withdrawals, and transfers
- **‚öñÔ∏è Dispute Resolution**: Built-in arbitration system for conflict resolution
- **‚≠ê Reputation System**: Track user history and build marketplace trust
- **‚è∞ Time-Based Controls**: Automatic expiry and deadline management
- **Ì≤∏ Platform Fees**: Configurable fee structure for sustainability
- **Ìª°Ô∏è Security First**: Comprehensive input validation and state management

## Smart Contract Architecture

### Core Components

1. **Escrow Management**: Create, fund, complete, and cancel escrows
2. **Balance System**: User deposit/withdrawal functionality
3. **State Machine**: Secure state transitions (Created ‚Üí Funded ‚Üí Completed)
4. **Dispute System**: Raise disputes and arbiter resolution
5. **Reputation Tracking**: User transaction history and trust metrics

### Escrow States

- `STATE-CREATED (1)`: Escrow created, awaiting funding
- `STATE-FUNDED (2)`: Buyer has deposited funds
- `STATE-COMPLETED (3)`: Transaction completed successfully
- `STATE-DISPUTED (4)`: Dispute raised, awaiting resolution
- `STATE-CANCELLED (5)`: Escrow cancelled or expired

## Getting Started

### Prerequisites

- Clarinet for local development and testing
- Understanding of Clarity smart contract language
- Basic knowledge of escrow and marketplace concepts

### Installation

1. Clone the repository:
```bash
git clone https://github.com/your-org/trustbridge-marketplace
cd trustbridge-marketplace
```

2. Initialize Clarinet project:
```bash
clarinet new trustbridge-marketplace
cd trustbridge-marketplace
```

3. Add the contract to your `Clarinet.toml`:
```toml
[contracts.secure-escrow]
path = "contracts/secure-escrow.clar"
```

### Deployment

1. Test the contract:
```bash
clarinet test
```

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

## Usage Guide

### 1. Deposit Funds

Before creating escrows, users need to deposit STX:

```clarity
;; Deposit 10,000 microSTX to your account
(contract-call? .secure-escrow deposit u10000)
```

### 2. Create Escrow

Buyers create escrow agreements with sellers:

```clarity
(contract-call? .secure-escrow create-escrow 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; seller
  u5000                                        ;; amount in microSTX
  "Web development services - 5 pages"         ;; description
  u1440)                                       ;; duration (10 days)
```

### 3. Fund Escrow

After creating, the buyer funds the escrow:

```clarity
;; Fund escrow with ID 1
(contract-call? .secure-escrow fund-escrow u1)
```

### 4. Complete Transaction

When satisfied with delivery, buyer completes the escrow:

```clarity
;; Complete escrow - releases funds to seller
(contract-call? .secure-escrow complete-escrow u1)
```

### 5. Handle Disputes

If there's an issue, either party can raise a dispute:

```clarity
(contract-call? .secure-escrow dispute-escrow 
  u1 
  "Product not as described - missing features")
```

### 6. Check Status

Monitor escrow and reputation status:

```clarity
;; Get escrow details
(contract-call? .secure-escrow get-escrow u1)

;; Check user reputation
(contract-call? .secure-escrow get-user-reputation 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## Configuration

### System Parameters

- **Minimum Escrow Amount**: `1,000` microSTX
- **Platform Fee**: `2.5%` (250 basis points)
- **Max Dispute Window**: `30 days` (4,320 blocks)
- **Default Dispute Window**: `10 days` (1,440 blocks)

### Admin Functions (Owner Only)

```clarity
;; Update platform fee (max 10%)
(contract-call? .secure-escrow set-platform-fee u500) ;; 5%

;; Update dispute resolution timeframe
(contract-call? .secure-escrow set-dispute-window u2880) ;; 20 days
```

## Transaction Flow

### Happy Path
1. **Buyer creates escrow** ‚Üí `STATE-CREATED`
2. **Buyer funds escrow** ‚Üí `STATE-FUNDED`
3. **Seller delivers goods/services**
4. **Buyer confirms and completes** ‚Üí `STATE-COMPLETED`
5. **Funds released to seller** (minus platform fee)
6. **Reputation updated** for both parties

### Dispute Path
1. **Transaction funded** ‚Üí `STATE-FUNDED`
2. **Issue arises** ‚Üí Either party disputes ‚Üí `STATE-DISPUTED`
3. **Arbiter reviews** dispute details
4. **Arbiter makes decision** ‚Üí Funds distributed accordingly
5. **State updated** ‚Üí `STATE-COMPLETED`
6. **Reputation marked** as disputed transaction

## Security Features

### Input Validation
- Principal address validation
- Amount and duration bounds checking
- String length and content validation
- State transition guards

### Access Controls
- Role-based permissions (buyer, seller, arbiter)
- Owner-only administrative functions
- State-based action restrictions

### Fund Safety
- Escrow fund isolation
- Automatic refunds on expiry
- Protected fund transfers
- Balance verification

## Error Handling

The contract includes comprehensive error codes:

- `u100`: Unauthorized access
- `u101`: Escrow not found
- `u102`: Invalid state for operation
- `u103`: Insufficient funds
- `u104`: Already exists
- `u105`: Escrow expired
- `u106`: Invalid input parameters
- `u107`: Dispute-related errors

## Reputation System

### Metrics Tracked
- **Completed Deals**: Total successful transactions
- **Disputed Deals**: Number of transactions that went to arbitration
- **Total Volume**: Cumulative transaction value
- **Trust Score**: Calculated reliability metric

### Building Trust
Users with higher completed deals and lower dispute rates build stronger marketplace reputation, encouraging good behavior and repeat business.

## Testing

### Unit Tests

```clarity
;; Test escrow creation
(define-test test-create-escrow
  (let ((result (contract-call? .secure-escrow create-escrow 
                  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
                  u5000
                  "Test transaction"
                  u1440)))
    (unwrap! result false)))

;; Test funding flow
(define-test test-fund-escrow
  (begin
    (unwrap! (contract-call? .secure-escrow deposit u10000) false)
    (let ((escrow-id (unwrap! (contract-call? .secure-escrow create-escrow 
                                'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
                                u5000 "Test" u1440) false)))
      (unwrap! (contract-call? .secure-escrow fund-escrow escrow-id) false))))
```

## Use Cases

### E-commerce Marketplaces
- Product sales with delivery confirmation
- Digital goods and services
- Cross-border transactions

### Freelance Platforms
- Service delivery milestones
- Project-based payments
- Skill-based services

### P2P Trading
- Asset exchanges
- Local marketplace transactions
- High-value item sales

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Roadmap

- [ ] Multi-token support (SIP-010 tokens)
- [ ] Milestone-based escrows
- [ ] Multi-party escrows
- [ ] Integration with external price oracles
- [ ] Mobile wallet compatibility
- [ ] Automated dispute resolution with AI

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Acknowledgments

- Clarity language documentation
- Escrow and marketplace best practices
- Community feedback and testing

## Support

For questions and support:

- Create an issue in this repository
- Join our community Discord
- Check the documentation wiki

---

**Built with Ì¥í for secure decentralized commerce**

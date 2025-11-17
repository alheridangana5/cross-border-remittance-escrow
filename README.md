
A decentralized smart contract solution built on Stacks blockchain that enables fast, low-cost international money transfers with automatic escrow protection and confirmation-based release mechanisms.

## Overview

This system provides a trustless escrow mechanism for cross-border remittances, eliminating the need for traditional intermediaries while ensuring funds are only released when transfer conditions are met. The contract manages the entire lifecycle of remittance transactions from initiation to completion.

## Core Features

### Escrow Management
- Create remittance escrows with designated sender, recipient, and amount
- Lock funds securely in the contract during transfer processing
- Automatic release upon successful confirmation
- Cancellation protection with time-based locks

### Confirmation System
- Multi-party confirmation mechanism
- Designated confirmer role for transaction validation
- Prevents unauthorized fund releases
- Timestamp tracking for audit trails

### Fee Structure
- Configurable service fees (default 0.5%)
- Fee collection mechanism for platform sustainability
- Transparent fee calculation
- Owner-controlled fee adjustments

### Transaction States
- **Pending**: Escrow created, awaiting confirmation
- **Confirmed**: Transaction validated, ready for release
- **Completed**: Funds successfully transferred to recipient
- **Cancelled**: Transaction terminated, funds returned to sender

### Administrative Controls
- Contract owner management
- Fee parameter adjustments
- Emergency pause functionality
- Platform fee withdrawal

## Technical Architecture

### Data Structures

**Remittance Escrow**
- Unique identifier for each transaction
- Sender and recipient addresses
- Locked amount and fee calculation
- Confirmer authorization
- Status tracking
- Creation and confirmation timestamps

**Configuration**
- Platform fee percentage
- Contract pause state
- Accumulated fee balance

### Security Features

- Owner-only administrative functions
- State validation for all operations
- Reentrancy protection through status checks
- Balance verification before transfers
- Time-based operation constraints

## Usage

### Creating a Remittance

```clarity
(contract-call? .remittance-escrow create-remittance 
    u1000000         ;; amount in micro-STX
    'ST2RECIPIENT    ;; recipient address
    'ST3CONFIRMER)   ;; confirmer address
```

### Confirming a Transfer

```clarity
(contract-call? .remittance-escrow confirm-remittance u1)
```

### Completing the Transfer

```clarity
(contract-call? .remittance-escrow release-funds u1)
```

### Cancelling a Remittance

```clarity
(contract-call? .remittance-escrow cancel-remittance u1)
```

## Benefits

- **Cost Efficiency**: Significantly lower fees compared to traditional remittance services
- **Speed**: Near-instant transaction processing once confirmed
- **Transparency**: All operations recorded on blockchain
- **Security**: Cryptographic protection and escrow guarantees
- **Accessibility**: Available 24/7 without banking hours restrictions
- **Trustless**: No need to trust centralized intermediaries

## Configuration

Default platform fee: 0.5% (50 basis points)
Minimum remittance: 1 micro-STX
Maximum remittance: Limited only by sender balance

## Development

Built with Clarity smart contract language for the Stacks blockchain. The contract emphasizes simplicity, security, and reliability for production use in real-world remittance scenarios.

## License

Open source - use and modify as needed for your remittance solutions.

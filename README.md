
A blockchain-based marketplace for renting construction and farming equipment with built-in escrow protection. This smart contract enables equipment owners to list their assets for rent while providing secure payment handling and dispute resolution mechanisms.

## Overview

The Equipment Rental Platform allows equipment owners to monetize their idle assets by listing them for rent on the blockchain. Renters can browse available equipment, create rental agreements, and make payments that are held in escrow until the rental period completes successfully.

## Core Features

### Equipment Listing Management
- Register equipment with detailed specifications (type, model, hourly/daily rates)
- Set availability status and rental terms
- Update pricing and equipment details
- Deactivate listings when equipment is unavailable

### Rental Agreement System
- Create time-based rental agreements with start and end times
- Automatic escrow deposit handling
- Security deposit requirements for high-value equipment
- Rental status tracking (pending, active, completed, disputed)

### Escrow Protection
- Funds held securely until rental completion
- Automatic release to equipment owner upon successful completion
- Security deposits returned to renters after equipment verification
- Dispute mechanism with partial refund capabilities

### Revenue Tracking
- Track total earnings per equipment owner
- Monitor rental history and completion rates
- Calculate platform fees (5% of rental amount)

## Smart Contract Functions

### Owner Functions
- `list-equipment` - Register new equipment for rent
- `update-equipment-status` - Mark equipment as available/unavailable
- `update-equipment-pricing` - Modify rental rates
- `confirm-equipment-return` - Verify equipment condition and release escrow

### Renter Functions
- `create-rental-agreement` - Book equipment for specific time period
- `complete-rental` - Mark rental as completed
- `dispute-rental` - Raise concerns about equipment or rental terms

### Query Functions
- `get-equipment-details` - Retrieve equipment information
- `get-rental-details` - View rental agreement information
- `get-owner-revenue` - Check total earnings for equipment owner
- `calculate-rental-cost` - Preview total cost before booking

## Technical Specifications

- Built with Clarity smart contract language
- Supports both hourly and daily rental rates
- Security deposits calculated as percentage of total rental cost
- Platform fee: 5% of rental amount
- Timestamp-based rental period validation
- Escrow balance tracking per rental agreement

## Usage Example

1. Equipment owner lists a bulldozer at 150 STX per hour
2. Renter creates a rental agreement for 8 hours (1200 STX + 120 STX security deposit)
3. Funds are locked in escrow automatically
4. After rental period, owner confirms equipment return
5. Owner receives 1140 STX (rental minus 5% platform fee)
6. Renter receives 120 STX security deposit refund

## Security Features

- Owner-only access controls for equipment management
- Escrow prevents payment disputes
- Security deposits protect against equipment damage
- Status validation prevents double-booking
- Timestamp validation ensures rental period integrity

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks blockchain wallet
- Basic understanding of Clarity smart contracts

### Installation
```bash
clarinet new equipment-rental-platform
cd equipment-rental-platform
clarinet contract new rental-marketplace
clarinet check
```

### Testing
```bash
clarinet test
```

## Project Structure
```
equipment-rental-platform/
├── contracts/
│   └── rental-marketplace.clar
├── tests/
│   └── rental-marketplace.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## License

MIT License - Open source rental marketplace for the Stacks ecosystem.

# 🩸 Decentralized Blood Bank Tracker

A blockchain-based blood donation tracking system that rewards donors with NFT badges for their contributions. Built on the Stacks blockchain using Clarity smart contracts.

## 🌟 Features

- 🏥 **Blood Bank Registration**: Register and manage blood banks
- 👤 **Donor Registration**: Register donors with blood type information
- 🩸 **Blood Donation Tracking**: Track all blood donations with timestamps
- 📊 **Inventory Management**: Monitor blood inventory levels by type
- 🏆 **NFT Badge Rewards**: Automatic badge awards for milestone donations
- 🔒 **Secure Access Control**: Bank owners control their inventory

## 🏆 Badge System

- 🥉 **Bronze Donor**: 5 donations
- 🥈 **Silver Donor**: 10 donations  
- 🥇 **Gold Donor**: 25 donations

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Installation

```bash
clarinet new blood-bank-tracker
cd blood-bank-tracker
```

Copy the contract code into `contracts/Decentralized-Blood-Bank-Tracker.clar`

### Testing

```bash
clarinet console
```

## 📋 Usage

### Initialize the Contract

```clarity
(contract-call? .Decentralized-Blood-Bank-Tracker initialize-default-badges)
```

### Register a Blood Bank

```clarity
(contract-call? .Decentralized-Blood-Bank-Tracker register-blood-bank "City Hospital" "123 Main St, City")
```

### Register as a Donor

```clarity
(contract-call? .Decentralized-Blood-Bank-Tracker register-donor "John Doe" "O+")
```

### Donate Blood

```clarity
(contract-call? .Decentralized-Blood-Bank-Tracker donate-blood u1 "O+" u2)
```

### Check Blood Inventory

```clarity
(contract-call? .Decentralized-Blood-Bank-Tracker get-blood-inventory u1 "O+")
```

### Use Blood (Bank Owner Only)

```clarity
(contract-call? .Decentralized-Blood-Bank-Tracker use-blood u1 "O+" u1)
```

### Check Donor Information

```clarity
(contract-call? .Decentralized-Blood-Bank-Tracker get-donor 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## 🔍 Read-Only Functions

- `get-blood-bank(bank-id)` - Get blood bank details
- `get-blood-inventory(bank-id, blood-type)` - Check inventory levels
- `get-donor(donor)` - Get donor information
- `get-donation(donor, donation-id)` - Get specific donation details
- `has-badge(donor, badge-id)` - Check if donor has specific badge
- `get-badge-metadata(badge-id)` - Get badge information

## 🛡️ Security Features

- Only blood bank owners can use their inventory
- Only contract owner can create new badge types
- Donors must be registered before donating
- All transactions are recorded on-chain

## 🎯 Blood Types Supported

- A+, A-, B+, B-, AB+, AB-, O+, O-

## 📊 Error Codes

- `u100` - Not authorized
- `u101` - Blood bank already exists
- `u102` - Blood bank not found
- `u103` - Donor not found
- `u104` - Insufficient blood
- `u105` - Invalid blood type
- `u106` - Badge not found
- `u107` - Already owns badge

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## 📄 License

This project is open source and available under the MIT License.

## 🆘 Support

For questions and support, please open an issue in the repository.

---

Made with ❤️ for the blockchain community
```

**Git Commit Message:**
```
feat: implement decentralized blood bank tracker with NFT rewards
```

**GitHub Pull Request Title:**
```
🩸 Add Decentralized Blood Bank Tracker Smart Contract
```

**GitHub Pull Request Description:**
```
## Summary
Added a comprehensive decentralized blood bank tracking system that manages blood donations and rewards donors with NFT badges.

## Features Added
- Blood bank registration and management system
- Donor registration with blood type tracking
- Blood donation recording with automatic inventory updates
- NFT badge reward system for milestone donations (5, 10, 25 donations)
- Inventory management for blood banks
- Secure access controls for bank operations

## Technical Details
- Built using Clarity smart contracts for Stacks blockchain
- Implements NFT standard for donor badges
- Uses maps for efficient data storage and retrieval
- Includes comprehensive error handling
- Features read-only functions for data queries

## Testing
- All functions tested for proper authorization
- Edge cases handled with appropriate error codes
- Badge awarding system validated for milestone tracking

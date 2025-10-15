# StoveFi - Clean Cookstove Token System 🔥♻️

## Overview

StoveFi is a blockchain-based system that incentivizes the adoption of clean cookstoves through tokenized subsidies and rewards. The platform addresses the critical environmental and health issues caused by traditional cooking methods while providing economic incentives for sustainable cooking solutions.

## Problem Statement

- **Health Impact**: Over 3 billion people worldwide rely on inefficient cooking methods that produce harmful smoke
- **Environmental Damage**: Traditional cookstoves contribute to deforestation and carbon emissions
- **Economic Barriers**: Clean cookstoves have higher upfront costs that prevent adoption
- **Verification Issues**: Difficulty in tracking and verifying clean cookstove usage

## Solution

StoveFi creates a decentralized system that:

1. **Registers Clean Cookstoves**: Verified stove manufacturers and models are registered on-chain
2. **Tracks Ownership**: Users can register their clean cookstove ownership with proof of purchase
3. **Distributes Subsidies**: Automated token distribution based on stove efficiency ratings
4. **Incentivizes Usage**: Ongoing rewards for verified clean cookstove usage
5. **Carbon Credits**: Integration with carbon offset markets for additional value

## System Architecture

### Core Contracts

1. **Cookstove Registry (`cookstove-registry.clar`)**
   - Stove model registration and verification
   - Manufacturer whitelist management
   - Ownership tracking and transfers
   - Usage verification and reporting

2. **Subsidy Manager (`subsidy-manager.clar`)**
   - Token distribution and subsidy calculations
   - Usage-based rewards system
   - Carbon credit token management
   - Penalty and compliance tracking

## Key Features

### For Stove Owners
- **Registration Rewards**: Immediate tokens upon registering a verified clean cookstove
- **Usage Incentives**: Ongoing rewards for consistent usage reporting
- **Carbon Credits**: Earn tradeable carbon offset tokens
- **Subsidy Claims**: Access to government and NGO subsidy programs

### For Manufacturers
- **Product Registration**: List verified clean cookstove models
- **Quality Assurance**: Efficiency rating system and verification
- **Market Access**: Connect with subsidized buyers
- **Impact Tracking**: Monitor environmental impact of products

### For Organizations
- **Bulk Subsidies**: Distribute subsidies to large groups efficiently
- **Impact Measurement**: Track real-world environmental impact
- **Compliance Monitoring**: Ensure proper usage and maintenance
- **Data Analytics**: Access aggregated usage and impact data

## Token Economics

### StoveFi Token (STOVE)
- **Initial Supply**: 100,000,000 STOVE
- **Distribution**: 
  - 40% - User subsidies and rewards
  - 30% - Manufacturer incentives
  - 20% - Carbon credit backing
  - 10% - Platform operations

### Subsidy Mechanism
- Base subsidy calculated by stove efficiency rating (1-5 stars)
- Bonus multipliers for consistent usage reporting
- Geographic adjustments based on local environmental impact
- Time-based rewards for long-term adoption

## Usage Flow

1. **Manufacturer Registration**: Cookstove manufacturers register products with efficiency ratings
2. **Stove Purchase**: Users purchase verified clean cookstoves from registered manufacturers
3. **Ownership Registration**: Users register their stove with proof of purchase
4. **Subsidy Distribution**: Automated token distribution based on stove rating and local factors
5. **Usage Reporting**: Regular usage verification through various methods
6. **Reward Claims**: Users claim ongoing rewards and carbon credits
7. **Token Utilization**: Tokens used for maintenance, upgrades, or traded for other assets

## Environmental Impact

- **Carbon Reduction**: Each registered stove prevents ~2-4 tons of CO2 annually
- **Health Benefits**: Reduced indoor air pollution and respiratory diseases  
- **Forest Conservation**: Decreased demand for firewood and charcoal
- **Economic Development**: Local clean energy economy stimulation

## Technology Stack

- **Blockchain**: Stacks blockchain for smart contracts
- **Language**: Clarity for secure, predictable smart contracts
- **Testing**: Clarinet for contract development and testing
- **Frontend**: Web3 interface for user interaction
- **Verification**: IoT sensors and mobile app reporting

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for interaction

### Development Setup

```bash
# Clone the repository
git clone <repository-url>
cd StoveFi

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy to devnet
clarinet integrate
```

### Contract Interaction

```clarity
;; Register a new cookstove model
(contract-call? .cookstove-registry register-stove-model 
  "EcoStove-Pro" 
  u5 ;; 5-star efficiency
  u1000000) ;; 1000 STOVE base subsidy

;; Register ownership
(contract-call? .cookstove-registry register-ownership 
  u1 ;; stove model ID
  "proof-of-purchase-hash")

;; Claim subsidy
(contract-call? .subsidy-manager claim-registration-subsidy u1)
```

## Roadmap

### Phase 1 (Current)
- ✅ Core smart contracts development
- ✅ Basic registration and subsidy system
- ✅ Testing and security audits

### Phase 2
- 🔄 Mobile app for usage reporting
- 🔄 IoT sensor integration
- 🔄 Carbon credit marketplace

### Phase 3
- ⏳ Government partnership integration
- ⏳ Cross-chain bridge for broader access
- ⏳ Advanced impact analytics

### Phase 4
- ⏳ Global scaling and localization
- ⏳ AI-powered impact optimization
- ⏳ Integration with existing carbon markets

## Contributing

We welcome contributions from developers, environmental scientists, and clean energy advocates. Please read our contributing guidelines and submit pull requests for improvements.

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

- **Website**: https://stovefi.org
- **Email**: hello@stovefi.org
- **Twitter**: @StoveFi
- **Discord**: https://discord.gg/stovefi

---

*StoveFi: Cooking up a cleaner future, one stove at a time* 🌍
# Weekend Rest Plan Overcommitment Detector

## Overview

The Weekend Rest Plan Overcommitment Detector is a smart contract system built on the Stacks blockchain using Clarity. This system prevents the common pitfall of packing "recovery days" with too many activities, ensuring that weekends and rest periods remain genuinely restful.

## Problem Statement

Modern life often leads to overcommitting during planned downtime. What starts as a "relaxing weekend" quickly becomes filled with 19 errands, 3 brunches, endless social obligations, and accumulated favors to return. This defeats the purpose of rest and recovery.

## Solution

This smart contract system provides two key mechanisms:

1. **Relaxation Schedule Paradox Metric**: Quantifies how busy your downtime actually is
2. **Rain Check Accumulation Ledger**: Tracks favors owed after inevitable cancellations when you're overcommitted

## Architecture

### Smart Contracts

#### 1. relaxation-schedule-paradox-metric.clar
This contract scores the "business" of your downtime by:
- Tracking scheduled activities during rest periods
- Calculating an overcommitment score based on activity density
- Providing alerts when downtime becomes too packed
- Managing activity types and their stress weights

#### 2. rain-check-accumulation-ledger.clar
This contract audits social obligations by:
- Recording rain checks issued when canceling plans
- Tracking favors owed to different people
- Calculating accumulated social debt
- Managing rain check expiration and fulfillment

## Features

### Relaxation Schedule Paradox Metric
- **Activity Registration**: Add activities to your weekend schedule
- **Busyness Scoring**: Automatically calculate how overbooked you are
- **Threshold Alerts**: Get warnings when exceeding healthy activity limits
- **Activity Categories**: Different weights for errands, social events, chores, etc.
- **Time Block Analysis**: Evaluate free time remaining in your schedule

### Rain Check Accumulation Ledger
- **Rain Check Tracking**: Record when you cancel or postpone plans
- **Favor Ledger**: Maintain a balance of obligations per contact
- **Priority Scoring**: Track who you've let down most frequently
- **Repayment System**: Mark rain checks as fulfilled when you make it up
- **Debt Analysis**: View total outstanding social obligations

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Development Tool**: Clarinet
- **Contract Standard**: No external trait dependencies
- **Testing Framework**: Vitest with Clarinet SDK

## Data Structures

### Relaxation Schedule
```clarity
{
  user: principal,
  weekend-date: uint,
  activities: list,
  total-score: uint,
  is-overcommitted: bool
}
```

### Rain Check Record
```clarity
{
  issuer: principal,
  recipient: principal,
  reason: string-ascii,
  issue-date: uint,
  fulfilled: bool,
  priority: uint
}
```

## Getting Started

### Prerequisites
- Clarinet installed
- Node.js and npm
- Stacks wallet for testing

### Installation

```bash
# Clone the repository
git clone https://github.com/mxabdul81-cyber/Weekend-Rest-Plan-Overcommitment-Detector.git

# Navigate to project directory
cd Weekend-Rest-Plan-Overcommitment-Detector

# Install dependencies
npm install

# Check contracts
clarinet check
```

### Testing

```bash
# Run all tests
npm test

# Run specific contract tests
clarinet test tests/relaxation-schedule-paradox-metric_test.ts
clarinet test tests/rain-check-accumulation-ledger_test.ts
```

## Usage Examples

### Registering Weekend Activities
```clarity
(contract-call? .relaxation-schedule-paradox-metric add-activity 
  u20250215 
  "brunch" 
  u3)
```

### Checking Overcommitment Status
```clarity
(contract-call? .relaxation-schedule-paradox-metric get-weekend-score u20250215)
```

### Recording a Rain Check
```clarity
(contract-call? .rain-check-accumulation-ledger issue-rain-check 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  "Had to cancel dinner - too many weekend errands")
```

### Viewing Social Debt
```clarity
(contract-call? .rain-check-accumulation-ledger get-total-debt tx-sender)
```

## Configuration

### Activity Weight System
- Low-stress activities: 1-3 points
- Medium-stress activities: 4-7 points  
- High-stress activities: 8-10 points

### Overcommitment Threshold
- Default threshold: 20 points per day
- Configurable per user preferences

### Rain Check Priority
- First cancellation: Priority 1
- Second cancellation: Priority 2
- Third+ cancellation: Priority 3 (maximum)

## Development Roadmap

- [x] Core contract implementation
- [x] Basic activity tracking
- [x] Rain check system
- [ ] Web interface for easier interaction
- [ ] Mobile notifications for overcommitment warnings
- [ ] Integration with calendar apps
- [ ] Social network features for group planning
- [ ] Analytics dashboard for rest patterns

## Contributing

Contributions are welcome! Please feel free to submit issues or pull requests.

## License

MIT License - See LICENSE file for details

## Acknowledgments

Built with Clarinet and the Stacks ecosystem tools.

## Support

For questions or support, please open an issue on GitHub.

---

**Remember**: The goal is to keep your rest days actually restful. Use this tool to maintain healthy boundaries and genuine recovery time.

# Priority-Translator

A Clarity smart contract system that maps goals into actionable tasks and validates capacity constraints.

## Overview

Priority-Translator is a blockchain-based task management system designed to help individuals and teams translate quarterly goals into weekly top-3 priorities while ensuring realistic scope based on time and energy budgets.

## Core Features

### 1. Goal-to-Task Mapping
- Breaks down quarterly goals into manageable weekly tasks
- Automatically identifies the top 3 must-do priorities
- Maintains goal hierarchy and tracking
- Supports goal progress monitoring

### 2. Capacity Checking
- Validates task scope against available time budgets
- Considers energy levels and realistic constraints
- Prevents over-commitment
- Provides capacity utilization insights

## Smart Contracts

### goal-to-task-mapper.clar
Responsible for converting high-level goals into actionable weekly tasks. Features include:
- Goal creation and management
- Task generation from goals
- Priority ranking system
- Progress tracking
- Task completion validation

### capacity-check.clar
Handles capacity validation and resource management. Features include:
- Time budget allocation
- Energy level tracking
- Capacity utilization calculation
- Workload validation
- Warning system for over-commitment

## Technical Details

**Blockchain:** Stacks  
**Language:** Clarity  
**Framework:** Clarinet  

## Project Structure

```
Priority-Translator/
├── contracts/
│   ├── goal-to-task-mapper.clar
│   └── capacity-check.clar
├── tests/
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd Priority-Translator
```

2. Check contracts:
```bash
clarinet check
```

3. Run tests:
```bash
clarinet test
```

### Usage

#### Creating Goals
Goals represent quarterly objectives that need to be broken down into weekly tasks.

#### Generating Tasks
The goal-to-task-mapper contract automatically generates top-3 weekly priorities from your goals.

#### Checking Capacity
Before committing to tasks, validate against your time and energy budget using the capacity-check contract.

## Development

### Running Local Console
```bash
clarinet console
```

### Contract Deployment
```bash
clarinet deploy
```

## Design Principles

1. **Simplicity First:** Clean, maintainable code without unnecessary complexity
2. **No Cross-Contract Calls:** Each contract operates independently
3. **Transparent Logic:** All operations are verifiable on-chain
4. **User Sovereignty:** Users maintain full control over their goals and capacity data

## Data Privacy

All goal and capacity data is stored on-chain with user-specific isolation. Each user's data is accessible only through their principal address.

## Limitations

- No trait implementations or cross-contract interactions
- Maximum weekly task limit per goal
- Capacity calculations use simplified time/energy models

## Future Enhancements

- Advanced priority algorithms
- Team collaboration features
- Historical analytics
- Integration with external productivity tools

## License

MIT

## Contributing

Contributions are welcome! Please ensure all contracts pass `clarinet check` before submitting pull requests.

## Support

For issues and questions, please open a GitHub issue.

# 🏛️ On-Chain Budget Tracker for NGOs

A transparent blockchain-based budget tracking system built on Stacks that enables NGOs to manage funds with milestone-based releases and public accountability.

## 📋 Overview

This smart contract provides NGOs with a transparent way to:
- 📊 Track project budgets and spending on-chain
- 🎯 Set milestone-based fund releases
- 💰 Accept funding from multiple donors
- ✅ Require approvals before fund allocation
- 🔍 Provide full transparency to stakeholders

## 🚀 Features

### For NGOs
- **Project Creation**: Create budget-tracked projects with descriptions and total budgets
- **Milestone Management**: Break projects into milestones with specific targets and deadlines
- **Fund Allocation**: Allocate funds to approved milestones
- **Spending Tracking**: Record and track all expenditures with descriptions
- **Progress Reporting**: Mark milestones as completed when targets are met

### For Funders
- **Direct Funding**: Fund specific projects directly through the contract
- **Transparency**: View all project details, milestones, and spending history
- **Accountability**: Funds are only released when milestones are approved

### For Administrators
- **NGO Registration**: Register legitimate NGOs to use the platform
- **Milestone Approval**: Approve milestone completion for fund release
- **Oversight**: Monitor all projects and spending across the platform

## 🛠️ Usage Instructions

### 1. NGO Registration
```clarity
(contract-call? .On-Chain-Budget-Tracker register-ngo 'SP1EXAMPLE...)
```

### 2. Create a Project
```clarity
(contract-call? .On-Chain-Budget-Tracker create-project 
  "Clean Water Initiative" 
  "Providing clean water access to rural communities" 
  u1000000)
```

### 3. Fund a Project
```clarity
(contract-call? .On-Chain-Budget-Tracker fund-project u1 u100000)
```

### 4. Create Milestones
```clarity
(contract-call? .On-Chain-Budget-Tracker create-milestone 
  u1 
  "Well Construction Phase 1" 
  "Dig and install first community well" 
  u300000 
  u1000)
```

### 5. Approve Milestones
```clarity
(contract-call? .On-Chain-Budget-Tracker approve-milestone u1)
```

### 6. Allocate Funds
```clarity
(contract-call? .On-Chain-Budget-Tracker allocate-funds-to-milestone u1 u300000)
```

### 7. Spend Funds
```clarity
(contract-call? .On-Chain-Budget-Tracker spend-milestone-funds 
  u1 
  u50000 
  "Equipment purchase for well drilling")
```

## 📖 Read-Only Functions

- `get-project`: View project details
- `get-milestone`: View milestone information
- `get-project-funding`: Check funding amounts by funder
- `get-milestone-approval`: Check approval status
- `is-ngo-registered`: Verify NGO registration
- `get-contract-balance`: View total contract balance

## 🔒 Security Features

- ✅ Only registered NGOs can create projects
- ✅ Funds are held in contract until milestone approval
- ✅ Multi-signature approval system for milestone completion
- ✅ Deadline enforcement for milestone completion
- ✅ Spending limits based on allocated amounts

## 🎯 Error Codes

- `u100`: Unauthorized access
- `u101`: Resource not found
- `u102`: Invalid amount
- `u103`: Insufficient funds
- `u104`: Goal not met
- `u105`: Resource already exists
- `u106`: Invalid status
- `u107`: Deadline passed

## 🚀 Getting Started

1. Deploy the contract to Stacks blockchain
2. Register your NGO with the contract owner
3. Create your first project
4. Set up milestones with clear targets
5. Start accepting funding and tracking progress!

## 💡 Example Use Cases

- 🌍 **Environmental Projects**: Track carbon offset initiatives
- 🏥 **Healthcare Programs**: Monitor medical supply distribution
- 🎓 **Education Initiatives**: Manage scholarship and school building funds
- 🍽️ **Food Security**: Track meal program funding and distribution
- 🏠 **Housing Projects**: Monitor construction and renovation budgets

---

*Built with ❤️ for transparency and accountability in the NGO sector*
```

**Git Commit Message:**
```
feat: implement on-chain budget tracker for NGO transparency and milestone-based fund management

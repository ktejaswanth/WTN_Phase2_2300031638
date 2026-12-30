<div align="center">

<img src="Capstone_Project/Documentation/images/banner.svg" alt="StockPilot" width="100%"/>

# StockPilot

### Smart Inventory and Warehouse Management System

![Java](https://img.shields.io/badge/Java-17-orange?style=for-the-badge&logo=openjdk)
![Spring Boot](https://img.shields.io/badge/Spring_Boot-4.2-6DB33F?style=for-the-badge&logo=springboot)
![React](https://img.shields.io/badge/React-19-61DAFB?style=for-the-badge&logo=react)
![MySQL](https://img.shields.io/badge/MySQL-8.0-4479A1?style=for-the-badge&logo=mysql)
![Kafka](https://img.shields.io/badge/Apache_Kafka-Event_Driven-231F20?style=for-the-badge&logo=apachekafka)

**Wipro TalentNext | Java Full Stack Development | Phase 2**

</div>

---

## Repository Overview

This repository holds all the work done in the Wipro TalentNext Phase 2 Java Full Stack program: **33 day-wise lab practice exercises** and an individual **capstone project**.

The capstone, **StockPilot**, is a microservices based inventory and warehouse management system. It tracks products, stock levels, suppliers, warehouses and purchase orders, and turns low stock alerts into purchase orders automatically.

| [Capstone Project](Capstone_Project) | [Lab Exercises](Lab_Practice_Exercises) | [Setup Guide](Capstone_Project/Documentation/Setup_Guide.md) |
|:---:|:---:|:---:|
| StockPilot source and docs | Day 01 – Day 33 solutions | How to run the capstone |

## Repository Structure

```text
WTN_Phase2_2300031638/
├── Capstone_Project/
│   ├── backend/            # Spring Boot microservices (Maven multi-module)
│   ├── frontend/           # React + TypeScript + Vite app
│   ├── database/           # schema.sql
│   ├── Documentation/      # Architecture, database, setup, testing
│   ├── scripts/            # start-all.ps1 / stop-all.ps1
│   ├── docker-compose.yml
│   └── README.md
├── Lab_Practice_Exercises/
│   ├── Day-01-Spring-REST ... Day-13-GenAI-Mini-Project     # Backend
│   ├── Day-14-React-Setup ... Day-23-React-Mini-Project     # React
│   ├── Day-24-TypeScript ... Day-33-Angular-Material        # TypeScript & Angular
│   ├── Capstone-Project/   # Student Management Portal
│   ├── run.ps1
│   └── README.md
├── .gitignore
└── README.md
```

## 01. Capstone Project

### StockPilot — Smart Inventory and Warehouse Management

Businesses that keep stock in several warehouses often find out too late that an item has run out. Orders get placed by hand, supplier performance is not tracked, and stock movements are scattered across spreadsheets.

StockPilot brings all of this into one application. When stock reaches its reorder level the system raises a low stock alert, an admin turns the alert into a pre-filled purchase order, and receiving the goods updates the stock and closes the alert.

### Functional Modules

| Module | Functionality |
|--------|---------------|
| Authentication | JWT access tokens, rotating refresh tokens, admin approval, lockout, rate limiting |
| Catalogue | Products and categories, barcode and SKU search, CSV import and export |
| Suppliers | Supplier records with delivery scorecard |
| Warehouses | Multiple warehouses with zones and capacity meters |
| Stock | Inward, outward, transfers, adjustments, movement ledger |
| Purchasing | Draft → approval → sent → partial or full receipt |
| Alerts | Low stock alerts with suggested order quantity |
| Scan Desk | Receive or dispatch by barcode or SKU |
| Reorder Planner | Days of cover and order-by dates from real usage |
| Reports | Valuation, movement trend, ABC analysis, idle stock |
| Notifications | Live in-app notifications over server-sent events |
| Interface | Responsive layout, light and dark themes, role-based screens |

### User Roles

| Admin | Manager | Employee |
|-------|---------|----------|
| Approve new accounts | Manage products and suppliers | View products and stock |
| Manage warehouses | Create purchase orders | Receive and dispatch stock |
| Approve purchase orders | View reports | Use the scan desk |
| Manage team and roles | Handle low stock alerts | View notifications |

## 02. System Architecture

The React frontend talks only to the API Gateway. Every service registers with Eureka and owns its own MySQL database. Services call each other with OpenFeign for direct answers and publish Kafka events to announce changes.

```mermaid
flowchart TB
    UI[React Frontend :5173] --> GW[API Gateway :8090]
    GW --> EUR[Eureka Discovery :8761]
    GW --> AUTH[Auth :8101]
    GW --> USER[User :8102]
    GW --> PROD[Product :8103]
    GW --> SUP[Supplier :8104]
    GW --> WH[Warehouse :8105]
    GW --> INV[Inventory :8106]
    GW --> PO[Purchase Order :8107]
    GW --> NOTE[Notification :8108]
    AUTH & USER & PROD & SUP & WH & INV & PO & NOTE --> DB[(MySQL — 9 Databases)]
    AUTH & PROD & INV & PO -. events .-> K[(Kafka :9092)]
```

### Purchase Order Workflow

```mermaid
flowchart LR
    A[Stock Falls] --> B[Low Stock Alert] --> C[Draft PO] --> D[Approval] --> E[Sent to Supplier] --> F[Goods Received] --> G[Stock Updated] --> H[Alert Closed]
```

### Microservices and Responsibilities

| Service | Port | Responsibility |
|---------|-----:|----------------|
| Discovery Server | 8761 | Service registry |
| API Gateway | 8090 | Routing, token check, rate limit, circuit breakers |
| Auth Service | 8101 | Accounts, login, tokens, roles |
| User Service | 8102 | Staff profiles |
| Product Service | 8103 | Products and categories |
| Supplier Service | 8104 | Suppliers and scorecards |
| Warehouse Service | 8105 | Warehouses and zones |
| Inventory Service | 8106 | Stock, movements, alerts, reports |
| Purchase Order Service | 8107 | Purchase order workflow |
| Notification Service | 8108 | Notifications and live stream |

## Application Demonstration

### Application Preview

#### Homepage

<p align="center"><img src="Capstone_Project/Documentation/screenshots/home.png" alt="Homepage" width="100%"/></p>

#### Dashboard

<p align="center"><img src="Capstone_Project/Documentation/screenshots/dashboard.png" alt="Dashboard" width="100%"/></p>

#### Inventory

<p align="center"><img src="Capstone_Project/Documentation/screenshots/inventory.png" alt="Inventory" width="100%"/></p>

#### Reorder Planner

<p align="center"><img src="Capstone_Project/Documentation/screenshots/reorder-planner.png" alt="Reorder Planner" width="100%"/></p>

<p align="center">More screens are in the <a href="Capstone_Project/Documentation/screenshots">screenshots folder</a>.</p>

## 03. Technology Stack

| Layer | Technologies |
|-------|--------------|
| Frontend | React 19, TypeScript, Vite, Tailwind CSS |
| State & Data | TanStack Query, React Router |
| Charts | Recharts |
| Backend | Java 17, Spring Boot 4.2 |
| Microservices | Spring Cloud Gateway, Eureka, OpenFeign |
| Resilience | Resilience4j |
| Security | Spring Security, JWT, BCrypt |
| Persistence | Spring Data JPA, MySQL 8 |
| Messaging | Apache Kafka |
| API Docs | springdoc OpenAPI |
| Testing | JUnit 5, Mockito, Vitest |
| DevOps | Docker Compose, PowerShell scripts |
| Version Control | Git, GitHub |

## 04. Installation and Execution

### Prerequisites

- JDK 17 or newer
- Maven 3.9
- Node.js 20.19 or newer
- MySQL 8 on port 3306
- Docker Desktop (for Kafka)

### Project Setup

1. Clone the repository and open `Capstone_Project`.
2. Start Kafka: `docker compose up -d`
3. Start the backend: `.\scripts\start-all.ps1 -DbPassword "your-mysql-password"`
4. Go to the frontend: `cd frontend`
5. Install packages: `npm install`
6. Run the app: `npm run dev`

The databases are created automatically on first start. More details:

- [Setup_Guide.md](Capstone_Project/Documentation/Setup_Guide.md)
- [Capstone README](Capstone_Project/README.md)

### Application Access

| Application | Local URL |
|-------------|-----------|
| Frontend | http://localhost:5173 |
| API Gateway | http://localhost:8090 |
| Eureka Dashboard | http://localhost:8761 |

## 05. Project Deliverables

| Deliverable | Description | Access |
|-------------|-------------|--------|
| Backend | Spring Boot microservices | [backend](Capstone_Project/backend) |
| Frontend | React application | [frontend](Capstone_Project/frontend) |
| Architecture | System design document | [Architecture.md](Capstone_Project/Documentation/Architecture.md) |
| Database Design | Schemas and relations | [Database_Design.md](Capstone_Project/Documentation/Database_Design.md) |
| Setup Guide | Installation steps | [Setup_Guide.md](Capstone_Project/Documentation/Setup_Guide.md) |
| Testing Report | Test results | [Testing_Report.md](Capstone_Project/Documentation/Testing_Report.md) |
| Database Script | SQL schema | [schema.sql](Capstone_Project/database/schema.sql) |
| Run Scripts | Start and stop all services | [scripts](Capstone_Project/scripts) |

## 06. Lab Practice Exercises

Day-wise solutions for the hands-on labs. One Student Management System is built up from start to end. Run any day with `.\run.ps1 <day>` inside the folder.

| Module | Exercise Range | Total | Source Code |
|--------|:--------------:|:-----:|-------------|
| Backend | Day 01 – 13 | 13 | [Lab_Practice_Exercises](Lab_Practice_Exercises) |
| React | Day 14 – 23 | 10 | [Lab_Practice_Exercises](Lab_Practice_Exercises) |
| TypeScript & Angular | Day 24 – 33 | 10 | [Lab_Practice_Exercises](Lab_Practice_Exercises) |
| **Total** | **Day 01 – 33** | **33** | |

### Backend Development

Spring REST, Spring Data JPA, advanced JPA, exception handling and validation, testing and mocking, OpenAPI, monolith to microservices, Eureka, API Gateway, Resilience4j, Kafka, GenAI mini project.

### React Development

Project setup, components and JSX, props and state, events, refs and lifecycle, forms, HOC and render props, Context API and React Router, Node.js, API integration, mini project.

### Angular Development

TypeScript, Angular CLI, data binding, directives and pipes, component communication, lifecycle hooks, services and DI, routing and REST, forms, Angular Material.

## 07. Developer Information

| | |
|---|---|
| **Name** | K Tejaswanth |
| **Roll Number** | 2300031638 |
| **University** | KL University |
| **Program** | B.Tech CSE |
| **Training** | Wipro TalentNext Phase 2 |
| **Capstone** | StockPilot |

---

<div align="center">

**StockPilot — Smart Inventory and Warehouse Management**

Wipro TalentNext · Java Full Stack Development

</div>

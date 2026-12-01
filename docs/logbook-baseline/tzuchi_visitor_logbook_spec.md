# System Requirements & Architecture Specification
**Project:** Event Registration & Visitor Logbook System  
**Context:** Official Visitor Management & Partner Engagement Portal  
**Organization:** Tzu Chi Foundation Mozambique  
**Version:** 1.0  
**Date:** September 2026  

---

## 1. Executive Summary & Project Objectives

The **Tzu Chi Foundation Mozambique Visitor & Event Management System** is a lightweight, high-reliability web-based information system. It is designed to streamline visitor registration, official delegation tracking, and partner engagement monitoring at Tzu Chi facilities, field sites, and community centers across Mozambique (including Maputo, Beira, Nhamatanda, and Sofala Province).

### Primary Goals
1. **Streamline Guest Onboarding:** Provide a fast, digital check-in interface for visiting delegations, potential international donors, local institutional partners, and government officials.
2. **Relational Data Integrity:** Utilize Supabase (PostgreSQL) to maintain relational integrity between structured event records and multi-visitor check-in details using foreign key constraints.
3. **Operational Transparency & Analytics:** Provide Foundation leadership and administrative personnel with real-time visibility into visitor footfall, delegation affiliations, and engagement history to nurture donor relationships.
4. **Deployable & Lightweight Footprint:** Host a zero-overhead frontend via GitHub Pages / Vercel connected to a serverless Supabase backend, making it fast to deploy, maintain, and scale without complex server management.

---

## 2. System Architecture & Tech Stack

```
                     +-----------------------------------+
                     |          Client Browser           |
                     |  (Tailwind CSS + Vanilla JS/React)|
                     +-----------------+-----------------+
                                       |
                                       | HTTPS / REST API
                                       v
                     +-----------------------------------+
                     |         Supabase Backend          |
                     |  +-----------------------------+  |
                     |  |  PostgreSQL Database        |  |
                     |  |  - Row Level Security (RLS) |  |
                     |  |  - Auto-generated REST APIs  |  |
                     |  +-----------------------------+  |
                     +-----------------------------------+
```

| Component | Selected Technology | Rationale & Functionality |
| :--- | :--- | :--- |
| **Database & API** | **Supabase (PostgreSQL)** | Cloud-native relational database providing instant RESTful endpoints, native foreign key support, built-in Row Level Security (RLS), and real-time listeners. |
| **Frontend UI** | **HTML5 / Vanilla JS / Tailwind CSS (CDN)** *(or Next.js/React)* | Lightweight, clean, responsive UI requiring no complex build tools for initial deployment. Ensures rapid client-side dynamic DOM updates and full mobile accessibility. |
| **Hosting & CI/CD** | **GitHub Pages** or **Vercel** | Direct Git repository integration, enabling automated continuous deployment upon `git push` with zero server hosting costs. |

---

## 3. Relational Database Schema Design (PostgreSQL)

The database schema relies on a primary relational model between `events` (parent entity) and `attendees` (child entity), ensuring referential integrity via Foreign Keys (`FOREIGN KEY ... REFERENCES`).

```
+------------------------------------+          +--------------------------------------------+
|              events                |          |                 attendees                  |
+------------------------------------+          +--------------------------------------------+
| PK  id          : UUID / BIGINT    | 1      * | PK  id             : UUID / BIGINT         |
|     title       : TEXT             |<---------| FK  event_id       : UUID (REFERENCES events)|
|     date        : TIMESTAMPTZ      |          |     full_name      : TEXT                  |
|     location    : TEXT             |          |     email          : TEXT                  |
|     category    : TEXT             |          |     organization   : TEXT                  |
|     description : TEXT             |          |     visitor_type   : TEXT                  |
|     created_at  : TIMESTAMPTZ      |          |     check_in_time  : TIMESTAMPTZ           |
+------------------------------------+          +--------------------------------------------+
```

### 3.1 SQL Data Definition Language (DDL) Script

```sql
-- Enable UUID extension if required
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. Create Events Table
CREATE TABLE public.events (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    title VARCHAR(255) NOT NULL,
    date TIMESTAMPTZ NOT NULL,
    location VARCHAR(255) NOT NULL,
    category VARCHAR(100) DEFAULT 'General Visit', -- e.g., 'Donor Delegation', 'Field Tour', 'Institutional Meeting'
    description TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Create Attendees Table with Foreign Key
CREATE TABLE public.attendees (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
    full_name VARCHAR(255) NOT NULL,
    email VARCHAR(255) NOT NULL,
    organization VARCHAR(255), -- Organization, NGO, Government Body, or Independent
    visitor_type VARCHAR(100) DEFAULT 'Partner', -- Options: 'Donor', 'Government Official', 'NGO Partner', 'Community Leader', 'VIP Guest'
    check_in_time TIMESTAMPTZ DEFAULT NOW(),
    notes TEXT
);

-- Indexing for Query Performance
CREATE INDEX idx_attendees_event_id ON public.attendees(event_id);
CREATE INDEX idx_events_date ON public.events(date);
```

---

## 4. Operational Workflows & User Interfaces

The system features two core user operational flows:

### 4.1 Visitor Check-in Portal (Public Facing)
1. **Event Selection:** The visitor selects the current active event, site visit, or delegation briefing from a dynamic dropdown list populated directly from `public.events`.
2. **Visitor Identity Form:** The visitor enters their full name, email address, affiliated organization/institution, and selects their visitor role/category.
3. **Form Submission:** Upon hitting **"Check In"**, an `INSERT` API call posts the record to `public.attendees`, storing the UTC timestamp automatically.
4. **Confirmation Screen:** Displays a warm Tzu Chi welcome message ("*Gratitude for your visit to Tzu Chi Mozambique*") alongside event details.

### 4.2 Admin Management Dashboard (Authenticated / Staff Facing)
1. **Event Summary Card:** Overview of upcoming and completed delegation visits.
2. **Filtered Visitor Log:** Interactive table allowing administrators to select any event and instantly filter the list of checked-in guests.
3. **Export & Reporting:** Quick aggregation of total attendees categorized by visitor type (Donors, Government Officials, Local Community Partners).

---

## 5. Security, Access Control & Deployment Plan

### 5.1 Supabase Row Level Security (RLS)
To protect sensitive visitor information while allowing public check-ins:

```sql
-- Enable RLS on both tables
ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendees ENABLE ROW LEVEL SECURITY;

-- Policy 1: Allow public read access to events
CREATE POLICY "Allow public read access to events" 
ON public.events FOR SELECT 
USING (true);

-- Policy 2: Allow public insert access for attendee check-in
CREATE POLICY "Allow public insert to attendees" 
ON public.attendees FOR INSERT 
WITH CHECK (true);

-- Policy 3: Allow authenticated staff users full access to attendees
CREATE POLICY "Allow authenticated staff access to attendees" 
ON public.attendees FOR ALL 
TO authenticated 
USING (true);
```

### 5.2 Deployment Steps

1. **Database Provisioning (Supabase):**
   * Create a new project in the Supabase Dashboard.
   * Run the SQL DDL script in the Supabase SQL Editor to provision `events` and `attendees` tables.
   * Obtain the `SUPABASE_URL` and `SUPABASE_ANON_KEY`.

2. **Frontend Configuration & GitHub Repository:**
   * Initialize a GitHub repository: `tzuchi-moz-visitor-log`.
   * Include `index.html` (Check-in form & Admin View) and `app.js` (Supabase JS Client initialization).
   * Store environment variables securely or configure `supabase-js` public client keys.

3. **Deployment (GitHub Pages / Vercel):**
   * Push code to `main` branch.
   * Enable GitHub Pages under Repository Settings -> Pages (Source: `main` branch).
   * Verify live production endpoint.

---

## 6. Sample Data & Demonstration Queries

### 6.1 Seed Data (Sample Events in Mozambique)

```sql
INSERT INTO public.events (title, date, location, category, description) VALUES
('Tzu Chi Foundation Mozambique - Donor & Partner Reception', '2026-10-15 09:00:00+02', 'Maputo Headquarters', 'Donor Delegation', 'Executive briefing and partner alignment meeting.'),
('Nhamatanda Agriculture & Community Center Field Tour', '2026-10-20 08:30:00+02', 'Nhamatanda District', 'Field Visit', 'Field demonstration of sustainable agriculture and community support programs.'),
('Sofala Educational & School Reconstruction Briefing', '2026-11-05 10:00:00+02', 'Beira Center', 'Institutional Meeting', 'Presentation of completed educational infrastructure projects.');
```

### 6.2 Relational Verification Query (JOIN Operation)

```sql
-- Query to output full visitor log with associated event title
SELECT 
    a.check_in_time,
    a.full_name,
    a.email,
    a.organization,
    a.visitor_type,
    e.title AS event_title,
    e.location
FROM public.attendees a
JOIN public.events e ON a.event_id = e.id
ORDER BY a.check_in_time DESC;
```

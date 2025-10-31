# Post-Launch Testimonials Strategy - Wall of Love

## Overview

After launch, collect authentic user testimonials via email, Twitter, and testimonial.to integration.

## Tools

### Testimonial.to Integration
- **Service:** https://testimonial.to
- **Purpose:** Collect video/text testimonials with form
- **Cost:** Free tier sufficient for starting out

### Setup Steps
1. Create testimonial.to account
2. Create collection form: "Share your Zaplr experience"
3. Add form link to thank-you email after purchase
4. Embed widget on website (optional)

## Collection Channels

### 1. Email Feedback
When customers email positive feedback:
1. Reply thanking them
2. Ask: "May I feature this on our website?"
3. Request: Name, Title, Company, Photo/Avatar
4. Add to testimonials array in `src/main.ts`

### 2. Twitter/Social Media
When users tweet about Zaplr:
1. Screenshot tweet (with permission)
2. OR ask if we can feature as text testimonial
3. Link to their Twitter profile

### 3. Testimonial.to Form
1. Send form link in post-purchase email
2. Review submissions weekly
3. Select best testimonials
4. Add to website

## Adding Testimonials to Website

### Step 1: Save avatar image
```bash
# Save to public/testimonials/ folder
public/testimonials/firstname-lastname.jpg
```

### Step 2: Add to testimonials array

Edit `src/main.ts`:

```typescript
const testimonials: Testimonial[] = [
  {
    quote: "Actual user quote here",
    name: "Full Name",
    title: "Job Title",
    company: "Company Name",
    avatar: "/testimonials/firstname-lastname.jpg"
  },
  // Add more...
];
```

### Step 3: Build and deploy

```bash
npm run build
# Deploy dist/ folder
```

## Quality Standards

### Good Testimonials
- ✅ Specific outcomes: "cut my time in half"
- ✅ Emotional: "can't imagine working without it"
- ✅ Credible: Real name, title, company
- ✅ Concise: 1-2 sentences

### Avoid
- ❌ Generic: "great product"
- ❌ Too long: 5+ sentences
- ❌ Anonymous: no name/title
- ❌ Fake: obviously made up

## Maintenance

### Regular Reviews
- Weekly: Check for new email feedback
- Weekly: Search Twitter for "@zaplr" mentions
- Monthly: Review testimonial.to submissions

### Rotation
- Keep 3-9 testimonials on homepage
- Rotate older testimonials to /reviews page
- Keep most impactful testimonials visible

## Legal

### Permissions Required
- Written approval for each testimonial
- Right to use name, photo, company name
- Store permissions in `docs/testimonial-permissions/`

### Template Email
```
Subject: Permission to feature your testimonial

Hi [Name],

Thank you for the kind words about Zaplr!

May I feature your quote on our website:

"[Their quote]"

With attribution:
[Name] - [Title] @ [Company]
[Photo/Avatar]

Please reply with "Yes, approved" if this is okay.

Thanks!
[Your name]
```

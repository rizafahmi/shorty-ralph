# Frontend Specification

## Main Page (Phoenix LiveView)

### Components
- Input field for long URL
- Submit button for link creation
- Loading indicator during validation
- Result display: short URL + copy button
- Inline error message for invalid URLs
- Optional read-only analytics (click count, last clicked)

### Behavior
- Paste → submit → immediate short URL return
- Validation feedback shown live
- Minimal JS; LiveView handles reactive updates

### Styling
- Tailwind CSS for responsive layout
- Mobile-friendly: large input and buttons
- Accessibility: proper ARIA labels and color contrast

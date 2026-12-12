# Firestore schema
`users/{uid}` parent profile · `users/{uid}/children/{childId}` (name, age, buddy, datasetConsent, dailyGoal) ·
`.../activitySessions/{sessionId}` · `.../adaptiveState/{targetId}` · `.../targetProgress/{targetId}` · `.../rewards/summary` ·
global read-only: `contentCategories`, `vocabularyTargets` · `consentRecords`. Rules: `firebase/firestore.rules` (owner-only; content read-only to signed-in users). Storage: retained audio only under the owner's path, only with consent.

# Revisor-Vapor

* DB Schema: [Link](https://easyrd.dev/workspace/migration1-6043fb05-6227-4430-a80e-c51de5bdc105)

## Chrome extension problem lookup

Send a GET with the active LeetCode problem URL in `platform_url` and include the existing Revisor session cookie.

```http
GET /api/revision-items/lookup?platform_url=https%3A%2F%2Fleetcode.com%2Fproblems%2Fcontains-duplicate%2F
```

| Status | Extension behavior |
| --- | --- |
| `200` with `{"id":"<saved-item-uuid>"}` | Show “Already saved,” “Go to problem,” and “Update.” |
| `200` with `{}` | Show “Add to Revisor.” |
| `400` with `{"error":true,"reason":"A supported problem URL is required."}` | Show a lookup error. |
| `401 Unauthorized` | Refresh the session and retry once, then show “Sign in to Revisor” if needed. |

Lookup reads only the signed-in user's library. Problem subpages and URLs with tracking parameters match the same saved item.

## References:

1. Stateless JWT Authentication: [Link](https://python.plainenglish.io/how-to-implement-google-oauth-in-fastapi-from-session-management-to-stateless-jwt-tokens-c0f7c7a1a317#bypass)
2. JWT: [Link](https://docs.vapor.codes/security/jwt/#key-collection) 

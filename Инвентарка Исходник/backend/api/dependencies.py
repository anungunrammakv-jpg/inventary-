import os

from fastapi import Header, HTTPException, status


def get_expected_token() -> str:
    return (os.environ.get("KVSHOP_API_TOKEN") or "").strip()


def verify_api_token(
    authorization: str | None = Header(None),
    x_api_token: str | None = Header(None),
) -> None:
    expected = get_expected_token()
    if not expected:
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="API token not configured",
        )
    got: str | None = None
    if authorization and authorization.lower().startswith("bearer "):
        got = authorization[7:].strip()
    elif x_api_token:
        got = x_api_token.strip()
    if not got or got != expected:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="Invalid or missing token")

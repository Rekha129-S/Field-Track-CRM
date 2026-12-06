from __future__ import annotations

import sys
from pathlib import Path

import pytest
from fastapi import HTTPException

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from auth_jwt import AuthUser  # noqa: E402
from main import EmployeeInviteRequest, invite_employee  # noqa: E402


class _InviteStore:
    def __init__(self):
        self.calls = []

    async def invite_employee(self, **kwargs):
        self.calls.append(kwargs)
        return {"user_id": "employee-1", "email": kwargs["email"]}


@pytest.mark.asyncio
async def test_invite_requires_manager_app_metadata():
    store = _InviteStore()
    employee = AuthUser(
        "employee-1",
        "employee@example.test",
        "authenticated",
        {"user_metadata": {"fieldtrack_role": "manager"}},
    )

    with pytest.raises(HTTPException) as error:
        await invite_employee(
            EmployeeInviteRequest(
                full_name="New Employee",
                employee_code="FT-100",
                email="new.employee@example.test",
            ),
            user=employee,
            db=store,
        )

    assert error.value.status_code == 403
    assert store.calls == []


@pytest.mark.asyncio
async def test_invite_normalizes_email_and_preserves_employee_identity():
    store = _InviteStore()
    manager = AuthUser(
        "manager-1",
        "manager@example.test",
        "authenticated",
        {"app_metadata": {"fieldtrack_role": "manager"}},
    )

    response = await invite_employee(
        EmployeeInviteRequest(
            full_name=" New Employee ",
            employee_code="FT-100",
            email=" NEW.EMPLOYEE@EXAMPLE.TEST ",
        ),
        user=manager,
        db=store,
    )

    assert response.ok is True
    assert response.email == "new.employee@example.test"
    assert response.employee_code == "FT-100"
    assert store.calls == [
        {
            "email": "new.employee@example.test",
            "full_name": "New Employee",
            "employee_code": "FT-100",
        }
    ]

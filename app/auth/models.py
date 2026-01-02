from pydantic import BaseModel, EmailStr
from typing import Optional

class UserRegister(BaseModel):
    fullName: str
    email: EmailStr
    mst: str 
    password: str

class UserLogin(BaseModel):
    email: EmailStr
    password: str
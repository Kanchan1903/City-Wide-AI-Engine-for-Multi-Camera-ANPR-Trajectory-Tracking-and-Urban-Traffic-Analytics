from fastapi import APIRouter, Depends, WebSocket, WebSocketDisconnect
from sqlalchemy.orm import Session
from typing import List

from database.database import get_db
from models.all_models import Alert
from schemas.api_schemas import AlertResponse

router = APIRouter(
    tags=["alerts"]
)

@router.get("/api/alerts", response_model=List[AlertResponse])
def get_alerts(limit: int = 50, db: Session = Depends(get_db)):
    """
    Returns recent alerts from the database.
    """
    return db.query(Alert).order_by(Alert.timestamp.desc()).limit(limit).all()

@router.websocket("/ws/alerts")
async def websocket_alerts(websocket: WebSocket):
    """
    WebSocket endpoint for real-time alerts.
    """
    await websocket.accept()
    try:
        while True:
            data = await websocket.receive_text()
            await websocket.send_text(f"Message text was: {data}")
    except WebSocketDisconnect:
        pass

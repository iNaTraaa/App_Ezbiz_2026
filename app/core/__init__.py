from .products.router import router as products_router
from .suppliers.router import router as suppliers_router
from .orders.router import router as orders_router
from .transactions.router import router as transactions_router
from .uploads.router import router as uploads_router
from .auth.router import router as auth_router
from .categories.router import router as categories_router
from .chat.router import router as chat_router
from .admin.router import router as admin_router
from .subscriptions.router import router as subscriptions_router
from .database import check_database_connections

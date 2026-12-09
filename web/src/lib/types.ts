import type { Status } from './status';
export interface OrderItem { product_id: string; title: string; option?: string; color?: string; qty: number; unit_price_paise: number }
export interface Order {
  id: string; number: number; customer_name: string; customer_phone: string; method: string; address?: string | null;
  zone_name?: string | null; delivery_fee_paise: number; note?: string | null; items: OrderItem[]; total_paise: number;
  status: Status; created_at: string; updated_at: string; confirmed_at?: string | null; shipped_at?: string | null;
  delivered_at?: string | null; returned_at?: string | null; cancel_reason?: string; courier?: string; tracking?: string; confirm_url?: string | null;
}
export interface Product {
  id: string; title: string; price_paise: number; compare_at_paise: number | null; description?: string | null;
  sold_out: boolean; stock: number | null; options: string[] | null; colors: string[] | null;
  size_stock: Record<string, number> | null; category_id: string | null; image_url: string | null; thumb_url: string | null;
  image_count: number; taps_7d: number; created_at: string;
}

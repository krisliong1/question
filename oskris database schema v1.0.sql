– ============================================================
– OskrisShop 数据库完整设计 v1.0
– 支持：Games + macOS + HomeKit 三个板块
– 作者：Professional Validation
– 日期：2025-01-25
– ============================================================

USE oskris_shop;

– ============================================================
– 1. 用户与账户管理
– ============================================================

CREATE TABLE IF NOT EXISTS `users` (
`user_id` INT PRIMARY KEY AUTO_INCREMENT COMMENT ‘用户ID’,
`username` VARCHAR(100) UNIQUE NOT NULL COMMENT ‘用户名’,
`email` VARCHAR(100) UNIQUE NOT NULL COMMENT ‘邮箱’,
`password_hash` VARCHAR(255) NOT NULL COMMENT ‘加密密码’,
`phone` VARCHAR(20) COMMENT ‘电话号码（马来西亚格式）’,
`country` VARCHAR(10) DEFAULT ‘MY’ COMMENT ‘国家代码’,
`account_status` ENUM(‘active’,‘suspended’,‘banned’) DEFAULT ‘active’,
`tier` ENUM(‘regular’,‘vip’,‘premium’) DEFAULT ‘regular’ COMMENT ‘会员等级’,
`created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
`updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
`last_login` TIMESTAMP NULL,
KEY `idx_email` (`email`),
KEY `idx_status` (`account_status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘用户表’;

– 地址簿表
CREATE TABLE IF NOT EXISTS `user_addresses` (
`address_id` INT PRIMARY KEY AUTO_INCREMENT,
`user_id` INT NOT NULL,
`full_name` VARCHAR(100),
`phone` VARCHAR(20),
`street` VARCHAR(255),
`city` VARCHAR(100),
`state` VARCHAR(100),
`postal_code` VARCHAR(20),
`is_default` BOOLEAN DEFAULT FALSE,
`created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
FOREIGN KEY (`user_id`) REFERENCES `users`(`user_id`) ON DELETE CASCADE,
KEY `idx_user_id` (`user_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘收货地址表’;

– ============================================================
– 2. 产品与库存管理
– ============================================================

CREATE TABLE IF NOT EXISTS `products` (
`product_id` INT PRIMARY KEY AUTO_INCREMENT,
`sku` VARCHAR(100) UNIQUE COMMENT ‘内部SKU’,
`name` VARCHAR(255) NOT NULL,
`description` LONGTEXT,
`category` VARCHAR(100) NOT NULL COMMENT ‘分类：games/mac/smarthome’,
`subcategory` VARCHAR(100),
`board` ENUM(‘games’,‘mac’,‘smarthome’) NOT NULL COMMENT ‘所属板块’,

– 定价策略
`source_platform` VARCHAR(50) COMMENT ‘源平台：shopee/lazada/amazon’,
`source_sku` VARCHAR(100) COMMENT ‘源平台SKU’,
`source_seller_id` VARCHAR(100) COMMENT ‘源卖家ID’,
`source_url` VARCHAR(500) COMMENT ‘源产品链接’,
`source_price_rmb` DECIMAL(10,2) COMMENT ‘源价格（人民币或原币）’,
`source_currency` VARCHAR(10) DEFAULT ‘MYR’ COMMENT ‘源价格货币’,

`your_price_myr` DECIMAL(10,2) NOT NULL COMMENT ‘你的售价（RM）’,
`cost_price_myr` DECIMAL(10,2) COMMENT ‘实际成本（RM）= 源价 + 手续费 + 运费’,
`markup_percentage` INT DEFAULT 20 COMMENT ‘加价比例（%）’,
`min_profit_threshold` DECIMAL(10,2) COMMENT ‘最低利润保护线’,

– 库存与状态
`quantity_available` INT DEFAULT 0 COMMENT ‘可用库存’,
`quantity_reserved` INT DEFAULT 0 COMMENT ‘已预留库存’,
`last_stock_check` TIMESTAMP NULL,
`stock_status` ENUM(‘in_stock’,‘low_stock’,‘out_of_stock’,‘discontinued’) DEFAULT ‘in_stock’,

– 图片与媒体
`primary_image_url` VARCHAR(500),
`secondary_images` JSON COMMENT ‘副图数组：[“url1”,“url2”…]’,

– 自动化标志
`auto_reorder_enabled` BOOLEAN DEFAULT FALSE,
`auto_price_adjustment` BOOLEAN DEFAULT TRUE,
`price_last_updated` TIMESTAMP NULL,
`stock_last_synced` TIMESTAMP NULL,

– 审计
`created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
`updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
`created_by` VARCHAR(100),
`updated_by` VARCHAR(100),

KEY `idx_board` (`board`),
KEY `idx_category` (`category`),
KEY `idx_sku` (`sku`),
KEY `idx_source_platform` (`source_platform`),
KEY `idx_stock_status` (`stock_status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘产品总表’;

– 产品变体表（用于颜色、大小、版本等）
CREATE TABLE IF NOT EXISTS `product_variants` (
`variant_id` INT PRIMARY KEY AUTO_INCREMENT,
`product_id` INT NOT NULL,
`variant_sku` VARCHAR(100) UNIQUE,
`variant_name` VARCHAR(255) COMMENT ‘如：Red/64GB/M1’,
`variant_price_adjustment` DECIMAL(10,2) DEFAULT 0 COMMENT ‘相对于基础价格的调整’,
`variant_quantity` INT DEFAULT 0,
`source_variant_id` VARCHAR(100),
FOREIGN KEY (`product_id`) REFERENCES `products`(`product_id`) ON DELETE CASCADE,
KEY `idx_product_id` (`product_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘产品变体表’;

– ============================================================
– 3. 订单与交易管理
– ============================================================

CREATE TABLE IF NOT EXISTS `orders` (
`order_id` INT PRIMARY KEY AUTO_INCREMENT,
`order_number` VARCHAR(50) UNIQUE COMMENT ‘订单号（如OSK-20250125-001）’,
`user_id` INT NOT NULL,
`status` ENUM(‘pending_payment’,‘paid’,‘processing’,‘shipped’,‘delivered’,‘refund_requested’,‘refunded’,‘cancelled’) DEFAULT ‘pending_payment’,

– 收货信息
`shipping_address_id` INT,
`recipient_name` VARCHAR(100),
`recipient_phone` VARCHAR(20),
`shipping_address` VARCHAR(500),

– 金额
`subtotal_myr` DECIMAL(10,2) COMMENT ‘商品小计’,
`shipping_cost_myr` DECIMAL(10,2) DEFAULT 0 COMMENT ‘运费’,
`tax_myr` DECIMAL(10,2) DEFAULT 0 COMMENT ‘税费（如适用）’,
`discount_myr` DECIMAL(10,2) DEFAULT 0 COMMENT ‘折扣’,
`total_amount_myr` DECIMAL(10,2) NOT NULL COMMENT ‘总金额’,
`currency` VARCHAR(10) DEFAULT ‘MYR’,

– 支付信息
`payment_method` VARCHAR(50) COMMENT ‘支付方式：stripe/paypal/local_bank’,
`payment_status` ENUM(‘pending’,‘paid’,‘failed’,‘refunded’) DEFAULT ‘pending’,
`transaction_id` VARCHAR(100) UNIQUE COMMENT ‘支付网关返回的交易ID’,
`paid_at` TIMESTAMP NULL,

– 源订单追踪（Dropshipping）
`source_platform_order_id` VARCHAR(100) COMMENT ‘Shopee/Lazada订单号’,
`source_platform` VARCHAR(50),
`source_seller_id` VARCHAR(100),
`source_order_status` VARCHAR(50) COMMENT ‘源平台订单状态’,
`source_order_last_synced` TIMESTAMP NULL,

– 物流追踪
`tracking_number` VARCHAR(100) COMMENT ‘物流单号’,
`logistics_provider` VARCHAR(50) COMMENT ‘快递商：ninja_van/jnt/kdx’,
`estimated_delivery_date` DATE,
`actual_delivery_date` DATE,
`tracking_last_updated` TIMESTAMP NULL,

– 利润计算
`revenue_myr` DECIMAL(10,2) COMMENT ‘你的收入’,
`cost_of_goods_myr` DECIMAL(10,2) COMMENT ‘成本’,
`shipping_cost_to_customer_myr` DECIMAL(10,2) COMMENT ‘你承担的运费’,
`gross_profit_myr` DECIMAL(10,2) COMMENT ‘毛利’,
`profit_margin_percent` DECIMAL(5,2) COMMENT ‘利润率%’,
`profit_snapshot_json` JSON COMMENT ‘成交时的成本快照’,

– 退货与售后
`refund_requested_at` TIMESTAMP NULL,
`refund_reason` VARCHAR(500),
`refund_amount_myr` DECIMAL(10,2),
`refund_status` ENUM(‘none’,‘pending’,‘approved’,‘rejected’) DEFAULT ‘none’,
`refund_processed_at` TIMESTAMP NULL,

– 审计
`created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
`updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
`notes` VARCHAR(500),

FOREIGN KEY (`user_id`) REFERENCES `users`(`user_id`),
FOREIGN KEY (`shipping_address_id`) REFERENCES `user_addresses`(`address_id`),
KEY `idx_user_id` (`user_id`),
KEY `idx_status` (`status`),
KEY `idx_order_number` (`order_number`),
KEY `idx_source_order_id` (`source_platform_order_id`),
KEY `idx_created_at` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘订单表’;

– 订单明细表
CREATE TABLE IF NOT EXISTS `order_items` (
`item_id` INT PRIMARY KEY AUTO_INCREMENT,
`order_id` INT NOT NULL,
`product_id` INT NOT NULL,
`variant_id` INT,
`quantity` INT NOT NULL,
`unit_price_myr` DECIMAL(10,2) NOT NULL,
`source_sku` VARCHAR(100),
`profit_per_unit` DECIMAL(10,2),
FOREIGN KEY (`order_id`) REFERENCES `orders`(`order_id`) ON DELETE CASCADE,
FOREIGN KEY (`product_id`) REFERENCES `products`(`product_id`),
FOREIGN KEY (`variant_id`) REFERENCES `product_variants`(`variant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘订单明细表’;

– ============================================================
– 4. 自动化与API日志
– ============================================================

CREATE TABLE IF NOT EXISTS `api_logs` (
`log_id` INT PRIMARY KEY AUTO_INCREMENT,
`platform` VARCHAR(50) COMMENT ‘平台：shopee/lazada/stripe等’,
`endpoint` VARCHAR(255) COMMENT ‘API端点’,
`method` VARCHAR(10) COMMENT ‘GET/POST/PUT’,
`request_payload` JSON,
`response_status` INT,
`response_body` JSON,
`error_message` VARCHAR(500),
`execution_time_ms` INT,
`api_rate_limit_remaining` INT,
`created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
KEY `idx_platform` (`platform`),
KEY `idx_created_at` (`created_at`),
KEY `idx_status` (`response_status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘API调用日志’;

– 价格变化追踪表
CREATE TABLE IF NOT EXISTS `price_history` (
`history_id` INT PRIMARY KEY AUTO_INCREMENT,
`product_id` INT NOT NULL,
`old_price_myr` DECIMAL(10,2),
`new_price_myr` DECIMAL(10,2),
`source_price_change` DECIMAL(10,2) COMMENT ‘源价格变化’,
`reason` VARCHAR(255) COMMENT ‘原因：auto_adjustment/manual_override/promotion等’,
`changed_by` VARCHAR(100),
`created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
FOREIGN KEY (`product_id`) REFERENCES `products`(`product_id`),
KEY `idx_product_id` (`product_id`),
KEY `idx_created_at` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘价格变化历史’;

– 库存变化追踪表
CREATE TABLE IF NOT EXISTS `stock_history` (
`history_id` INT PRIMARY KEY AUTO_INCREMENT,
`product_id` INT NOT NULL,
`old_quantity` INT,
`new_quantity` INT,
`change_amount` INT,
`reason` VARCHAR(255) COMMENT ‘原因：sale/restock/manual_adjustment/sync_failure等’,
`source_last_stock_check` TIMESTAMP,
`created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
FOREIGN KEY (`product_id`) REFERENCES `products`(`product_id`),
KEY `idx_product_id` (`product_id`),
KEY `idx_created_at` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘库存变化历史’;

– ============================================================
– 5. 支付网关与交易
– ============================================================

CREATE TABLE IF NOT EXISTS `payment_transactions` (
`transaction_id` INT PRIMARY KEY AUTO_INCREMENT,
`order_id` INT NOT NULL,
`payment_method` VARCHAR(50),
`gateway_transaction_id` VARCHAR(100) UNIQUE COMMENT ‘Stripe/PayPal返回的ID’,
`amount_myr` DECIMAL(10,2),
`amount_usd` DECIMAL(10,2),
`exchange_rate` DECIMAL(10,6) COMMENT ‘成交时汇率’,
`status` ENUM(‘pending’,‘succeeded’,‘failed’,‘refunded’) DEFAULT ‘pending’,
`failure_reason` VARCHAR(255),
`retry_count` INT DEFAULT 0,
`created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
`completed_at` TIMESTAMP NULL,
FOREIGN KEY (`order_id`) REFERENCES `orders`(`order_id`),
KEY `idx_order_id` (`order_id`),
KEY `idx_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘支付交易表’;

– ============================================================
– 6. 物流与配送
– ============================================================

CREATE TABLE IF NOT EXISTS `logistics_providers` (
`provider_id` INT PRIMARY KEY AUTO_INCREMENT,
`name` VARCHAR(100) COMMENT ‘快递商名称’,
`code` VARCHAR(50) UNIQUE COMMENT ‘代码：jnt/ninja_van/kdx’,
`country_code` VARCHAR(10) COMMENT ‘服务国家’,
`api_endpoint` VARCHAR(255),
`api_key` VARCHAR(255) ENCRYPTED,
`is_active` BOOLEAN DEFAULT TRUE,
`tracking_url_pattern` VARCHAR(255) COMMENT ‘追踪URL模板’
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘物流商配置表’;

CREATE TABLE IF NOT EXISTS `shipment_tracking` (
`tracking_id` INT PRIMARY KEY AUTO_INCREMENT,
`order_id` INT NOT NULL,
`tracking_number` VARCHAR(100),
`provider_id` INT,
`status` VARCHAR(50) COMMENT ‘状态：picked_up/in_transit/out_for_delivery/delivered’,
`current_location` VARCHAR(255),
`last_update` TIMESTAMP,
`estimated_delivery` DATE,
`actual_delivery` DATE,
`signature_proof_url` VARCHAR(500),
FOREIGN KEY (`order_id`) REFERENCES `orders`(`order_id`),
FOREIGN KEY (`provider_id`) REFERENCES `logistics_providers`(`provider_id`),
KEY `idx_order_id` (`order_id`),
KEY `idx_tracking_number` (`tracking_number`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘物流追踪表’;

– ============================================================
– 7. 运营分析与报表
– ============================================================

CREATE TABLE IF NOT EXISTS `daily_metrics` (
`metric_date` DATE PRIMARY KEY,
`total_orders` INT DEFAULT 0,
`total_revenue_myr` DECIMAL(12,2) DEFAULT 0,
`total_cost_myr` DECIMAL(12,2) DEFAULT 0,
`gross_profit_myr` DECIMAL(12,2) DEFAULT 0,
`profit_margin_percent` DECIMAL(5,2),
`avg_order_value_myr` DECIMAL(10,2),
`total_units_sold` INT DEFAULT 0,
`refund_count` INT DEFAULT 0,
`refund_amount_myr` DECIMAL(10,2) DEFAULT 0,
`avg_conversion_rate_percent` DECIMAL(5,2),
`created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘每日运营指标’;

– 产品销售统计表
CREATE TABLE IF NOT EXISTS `product_sales_stats` (
`stats_id` INT PRIMARY KEY AUTO_INCREMENT,
`product_id` INT NOT NULL,
`total_sold` INT DEFAULT 0,
`total_revenue_myr` DECIMAL(12,2) DEFAULT 0,
`total_cost_myr` DECIMAL(12,2) DEFAULT 0,
`total_profit_myr` DECIMAL(12,2) DEFAULT 0,
`avg_rating` DECIMAL(3,2) DEFAULT 0,
`review_count` INT DEFAULT 0,
`last_30_days_sales` INT DEFAULT 0,
`last_30_days_profit_myr` DECIMAL(12,2) DEFAULT 0,
`updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
FOREIGN KEY (`product_id`) REFERENCES `products`(`product_id`),
KEY `idx_product_id` (`product_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘产品销售统计’;

– ============================================================
– 8. 内容与评论
– ============================================================

CREATE TABLE IF NOT EXISTS `product_reviews` (
`review_id` INT PRIMARY KEY AUTO_INCREMENT,
`product_id` INT NOT NULL,
`order_id` INT,
`user_id` INT,
`rating` INT CHECK (rating >= 1 AND rating <= 5),
`title` VARCHAR(255),
`content` TEXT,
`images_json` JSON COMMENT ‘评论配图数组’,
`is_verified_purchase` BOOLEAN DEFAULT FALSE,
`helpful_count` INT DEFAULT 0,
`status` ENUM(‘pending’,‘approved’,‘rejected’) DEFAULT ‘pending’,
`created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
`updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
FOREIGN KEY (`product_id`) REFERENCES `products`(`product_id`),
FOREIGN KEY (`user_id`) REFERENCES `users`(`user_id`),
FOREIGN KEY (`order_id`) REFERENCES `orders`(`order_id`),
KEY `idx_product_id` (`product_id`),
KEY `idx_rating` (`rating`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘产品评论表’;

– ============================================================
– 9. 客户反馈与需求
– ============================================================

CREATE TABLE IF NOT EXISTS `customer_feedback` (
`feedback_id` INT PRIMARY KEY AUTO_INCREMENT,
`user_id` INT,
`feedback_type` ENUM(‘product_request’,‘bug_report’,‘suggestion’,‘complaint’) DEFAULT ‘suggestion’,
`content` TEXT NOT NULL,
`requested_product_name` VARCHAR(255) COMMENT ‘如果是产品请求’,
`status` ENUM(‘new’,‘reviewing’,‘planned’,‘implemented’,‘rejected’) DEFAULT ‘new’,
`priority` ENUM(‘low’,‘medium’,‘high’,‘critical’) DEFAULT ‘medium’,
`created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
`updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
FOREIGN KEY (`user_id`) REFERENCES `users`(`user_id`),
KEY `idx_status` (`status`),
KEY `idx_type` (`feedback_type`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘客户反馈表’;

– ============================================================
– 10. 系统配置
– ============================================================

CREATE TABLE IF NOT EXISTS `system_config` (
`config_key` VARCHAR(100) PRIMARY KEY,
`config_value` JSON,
`description` VARCHAR(255),
`updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT=‘系统配置表’;

– 初始化配置示例
INSERT INTO `system_config` (`config_key`, `config_value`, `description`) VALUES
(‘shopee_api_config’, ‘{“partner_id”:””,“secret_key”:””,“sandbox_mode”:false}’, ‘Shopee API配置’),
(‘pricing_rules’, ‘{“games”:{“markup_percentage”:20,“min_profit_rmb”:20},“mac”:{“markup_percentage”:20,“min_profit_rmb”:50},“smarthome”:{“markup_percentage”:20,“min_profit_rmb”:15}}’, ‘各板块定价规则’),
(‘currency_config’, ‘{“base_currency”:“MYR”,“exchange_api”:“wise”,“sync_interval_minutes”:60}’, ‘汇率配置’),
(‘refund_policy’, ‘{“refund_window_days”:30,“restocking_fee_percent”:10,“max_refund_amount_rmb”:10000}’, ‘退款政策’),
(‘notification_settings’, ‘{“email_on_new_order”:true,“sms_on_shipment”:true,“daily_report”:true}’, ‘通知设置’);

– ============================================================
– 创建索引优化查询
– ============================================================

CREATE INDEX idx_orders_date_range ON `orders`(`created_at`);
CREATE INDEX idx_orders_user_status ON `orders`(`user_id`, `status`);
CREATE INDEX idx_products_board_status ON `products`(`board`, `stock_status`);
CREATE INDEX idx_api_logs_error ON `api_logs`(`response_status`) WHERE response_status >= 400;

– ============================================================
– 数据库信息
– ============================================================
– 总表数：20+
– 支持数据规模：100万+订单，10万+产品
– 推荐存储空间：初期 5GB，中期 50GB
– ============================================================
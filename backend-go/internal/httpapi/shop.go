package httpapi

import (
	"fmt"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
)

type shopItemView struct {
	ID        int64  `json:"id"`
	Code      string `json:"item_code"`
	Name      string `json:"name"`
	Category  string `json:"category"`
	Slot      string `json:"slot"`
	Price     int    `json:"price_points"`
	Limited   bool   `json:"is_limited"`
	Emoji     string `json:"emoji"`
	OnSaleAt  string `json:"on_sale_at,omitempty"`
	OffSaleAt string `json:"off_sale_at,omitempty"`
	Owned     bool   `json:"owned"`
}

func (s *Server) handleShopItems(c *gin.Context, userID int64) {
	cat := c.Query("category")
	items := s.store.Items(true, time.Now())
	out := []shopItemView{}
	for _, it := range items {
		if cat != "" && cat != "all" && it.Category != cat {
			continue
		}
		out = append(out, shopItemView{
			ID: it.ID, Code: it.Code, Name: it.Name, Category: it.Category, Slot: it.Slot,
			Price: it.Price, Limited: it.Limited, Emoji: it.Emoji,
			OnSaleAt: it.OnSaleAt, OffSaleAt: it.OffSaleAt, Owned: s.store.Owns(userID, it.ID),
		})
	}
	c.JSON(http.StatusOK, gin.H{"items": out})
}

func (s *Server) handleBuy(c *gin.Context, userID int64) {
	var req struct {
		ItemID int64 `json:"item_id"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || req.ItemID == 0 {
		fail(c, 400, "item_id required")
		return
	}
	item, err := s.store.ItemByID(req.ItemID)
	if err != nil || !item.Enabled {
		fail(c, 404, "item not found")
		return
	}
	// 上架窗口校验（节日限定定时上下架）
	now := time.Now()
	if item.OnSaleAt != "" {
		if t, err := time.Parse(time.RFC3339, item.OnSaleAt); err == nil && now.Before(t) {
			fail(c, http.StatusForbidden, "item not on sale yet")
			return
		}
	}
	if item.OffSaleAt != "" {
		if t, err := time.Parse(time.RFC3339, item.OffSaleAt); err == nil && now.After(t) {
			fail(c, http.StatusForbidden, "item off sale")
			return
		}
	}
	if s.store.Owns(userID, item.ID) {
		fail(c, http.StatusConflict, "already owned")
		return
	}
	ok, err := s.store.TryDeduct(userID, item.Price, "shop_buy",
		fmt.Sprintf("%d", item.ID), fmt.Sprintf("buy:%d:%d", userID, item.ID))
	if err != nil {
		fail(c, 500, "server error")
		return
	}
	if !ok {
		fail(c, http.StatusPaymentRequired, "insufficient points")
		return
	}
	s.store.GrantItem(userID, item.ID)
	u, _ := s.store.UserByID(userID)
	c.JSON(http.StatusOK, gin.H{"item_id": item.ID, "points_balance": u.Points})
}

func (s *Server) handleInventory(c *gin.Context, userID int64) {
	c.JSON(http.StatusOK, gin.H{"items": s.store.Inventory(userID)})
}

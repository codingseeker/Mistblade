package asset

import (
	"container/list"
	"sync"
)

type CacheStats struct {
	Hits      int
	Misses    int
	Inserts   int
	Evictions int
	Entries   int
	Bytes     int
}

type Cache interface {
	Get(id ID) (any, bool)
	Put(id ID, v any, bytes int)
	Drop(id ID)
	Clear()
	Size() int
	Stats() CacheStats
}

type cacheEntry struct {
	id    ID
	value any
	bytes int
}

type BoundedCache struct {
	mu         sync.Mutex
	maxEntries int
	maxBytes   int
	bytes      int
	order      *list.List
	byID       map[ID]*list.Element
	hits       int
	misses     int
	inserts    int
	evictions  int
}

func NewCache(maxEntries, maxBytes int) *BoundedCache {
	return &BoundedCache{
		maxEntries: maxEntries,
		maxBytes:   maxBytes,
		order:      list.New(),
		byID:       make(map[ID]*list.Element),
	}
}

func (c *BoundedCache) Get(id ID) (any, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	el, ok := c.byID[id]
	if !ok {
		c.misses++
		return nil, false
	}
	c.hits++
	c.order.MoveToFront(el)
	return el.Value.(*cacheEntry).value, true
}

func (c *BoundedCache) Put(id ID, v any, bytes int) {
	c.mu.Lock()
	defer c.mu.Unlock()
	if el, ok := c.byID[id]; ok {
		old := el.Value.(*cacheEntry)
		c.order.MoveToFront(el)
		c.bytes = c.bytes - old.bytes + bytes
		old.value = v
		old.bytes = bytes
		c.inserts++
		return
	}
	ent := &cacheEntry{id: id, value: v, bytes: bytes}
	el := c.order.PushFront(ent)
	c.byID[id] = el
	c.bytes += bytes
	c.inserts++
	for (c.maxEntries > 0 && c.order.Len() > c.maxEntries) ||
		(c.maxBytes > 0 && c.bytes > c.maxBytes) {
		c.evictBack()
	}
}

func (c *BoundedCache) evictBack() {
	back := c.order.Back()
	if back == nil {
		return
	}
	ent := back.Value.(*cacheEntry)
	delete(c.byID, ent.id)
	c.order.Remove(back)
	c.bytes -= ent.bytes
	c.evictions++
}

func (c *BoundedCache) Drop(id ID) {
	c.mu.Lock()
	defer c.mu.Unlock()
	el, ok := c.byID[id]
	if !ok {
		return
	}
	ent := el.Value.(*cacheEntry)
	delete(c.byID, id)
	c.order.Remove(el)
	c.bytes -= ent.bytes
}

func (c *BoundedCache) Clear() {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.order.Init()
	c.byID = make(map[ID]*list.Element)
	c.bytes = 0
}

func (c *BoundedCache) Size() int {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.order.Len()
}

func (c *BoundedCache) Stats() CacheStats {
	c.mu.Lock()
	defer c.mu.Unlock()
	return CacheStats{
		Hits:      c.hits,
		Misses:    c.misses,
		Inserts:   c.inserts,
		Evictions: c.evictions,
		Entries:   c.order.Len(),
		Bytes:     c.bytes,
	}
}

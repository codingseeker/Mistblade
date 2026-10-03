package asset

import "testing"

func TestCachePutAndGet(t *testing.T) {
	c := NewCache(10, 0)
	c.Put("a", 42, 100)
	v, ok := c.Get("a")
	if !ok {
		t.Fatal("cache miss for inserted key")
	}
	if v.(int) != 42 {
		t.Fatalf("value = %v, want 42", v)
	}
}

func TestCacheMiss(t *testing.T) {
	c := NewCache(10, 0)
	_, ok := c.Get("missing")
	if ok {
		t.Fatal("expected miss")
	}
}

func TestCacheLRUEviction(t *testing.T) {
	c := NewCache(2, 0)
	c.Put("a", 1, 10)
	c.Put("b", 2, 10)
	c.Put("c", 3, 10)
	if _, ok := c.Get("a"); ok {
		t.Fatal("a should have been evicted")
	}
	c.Get("b")
	c.Put("d", 4, 10)
	if _, ok := c.Get("b"); !ok {
		t.Fatal("recently accessed b should survive")
	}
	if _, ok := c.Get("c"); ok {
		t.Fatal("c should have been evicted")
	}
	if _, ok := c.Get("d"); !ok {
		t.Fatal("d should be present")
	}
}

func TestCacheBytesEviction(t *testing.T) {
	c := NewCache(0, 200)
	c.Put("a", 1, 100)
	c.Put("b", 2, 100)
	c.Put("c", 3, 100)
	if _, ok := c.Get("a"); ok {
		t.Fatal("a should have been evicted by bytes")
	}
}

func TestCacheBytesUnlimitedWhenZero(t *testing.T) {
	c := NewCache(0, 0)
	for i := 0; i < 1000; i++ {
		c.Put(ID(string(rune('a'+i%26))+string(rune('0'+i/26))), i, 1000)
	}
	if c.Size() != 1000 {
		t.Fatalf("size = %d, want 1000", c.Size())
	}
}

func TestCacheEntriesUnlimitedWhenZero(t *testing.T) {
	c := NewCache(0, 0)
	for i := 0; i < 500; i++ {
		c.Put(ID(string(rune('A'+i%26))+string(rune('0'+i/26))), i, 10)
	}
	if c.Size() != 500 {
		t.Fatalf("size = %d, want 500", c.Size())
	}
}

func TestCacheDrop(t *testing.T) {
	c := NewCache(10, 0)
	c.Put("x", 100, 50)
	if c.Size() != 1 {
		t.Fatalf("size = %d, want 1", c.Size())
	}
	c.Drop("x")
	if _, ok := c.Get("x"); ok {
		t.Fatal("dropped key should not be found")
	}
	if c.Size() != 0 {
		t.Fatalf("size = %d, want 0", c.Size())
	}
}

func TestCacheDropMissingIsNoop(t *testing.T) {
	c := NewCache(10, 0)
	c.Drop("ghost")
	if c.Size() != 0 {
		t.Fatal("dropping nonexistent key must not change size")
	}
}

func TestCacheClear(t *testing.T) {
	c := NewCache(10, 0)
	c.Put("a", 1, 10)
	c.Put("b", 2, 20)
	c.Clear()
	if c.Size() != 0 {
		t.Fatalf("size = %d, want 0 after clear", c.Size())
	}
	if s := c.Stats().Entries; s != 0 {
		t.Fatalf("stats entries = %d, want 0", s)
	}
}

func TestCacheOverwriteUpdatesValue(t *testing.T) {
	c := NewCache(10, 0)
	c.Put("k", 1, 10)
	c.Put("k", 99, 10)
	v, ok := c.Get("k")
	if !ok || v.(int) != 99 {
		t.Fatalf("value = %v %v, want 99 true", v, ok)
	}
	if c.Size() != 1 {
		t.Fatal("overwrite must not increase size")
	}
}

func TestCacheStatsTracking(t *testing.T) {
	c := NewCache(5, 0)
	c.Put("a", 1, 10)
	c.Get("a")
	c.Get("miss")
	c.Get("a")
	s := c.Stats()
	if s.Hits != 2 {
		t.Fatalf("hits = %d, want 2", s.Hits)
	}
	if s.Misses != 1 {
		t.Fatalf("misses = %d, want 1", s.Misses)
	}
	if s.Inserts != 1 {
		t.Fatalf("inserts = %d, want 1", s.Inserts)
	}
	if s.Bytes != 10 {
		t.Fatalf("bytes = %d, want 10", s.Bytes)
	}
}

func TestCacheEvictionStats(t *testing.T) {
	c := NewCache(1, 0)
	c.Put("a", 1, 10)
	c.Put("b", 2, 20)
	s := c.Stats()
	if s.Evictions != 1 {
		t.Fatalf("evictions = %d, want 1", s.Evictions)
	}
	if s.Bytes != 20 {
		t.Fatalf("bytes = %d, want 20", s.Bytes)
	}
}

func TestCacheLRUMoveToFront(t *testing.T) {
	c := NewCache(2, 0)
	c.Put("a", 1, 10)
	c.Put("b", 2, 10)
	c.Get("a")
	c.Put("c", 3, 10)
	if _, ok := c.Get("a"); !ok {
		t.Fatal("a should survive after access")
	}
	if _, ok := c.Get("b"); ok {
		t.Fatal("b should have been evicted")
	}
}

func TestCacheUnlimitedEntries(t *testing.T) {
	c := NewCache(0, 0)
	for i := 0; i < 2000; i++ {
		c.Put(ID(string(rune(i))), i, 1)
	}
	if c.Size() != 2000 {
		t.Fatalf("size = %d, want 2000", c.Size())
	}
}

func TestCacheZeroBytesUnlimited(t *testing.T) {
	c := NewCache(100, 0)
	for i := 0; i < 100; i++ {
		c.Put(ID(string(rune('a'+i))), i, 10000)
	}
	if c.Size() != 100 {
		t.Fatalf("size = %d, want 100", c.Size())
	}
}

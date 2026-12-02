


local M = {}

local Cache = {}
Cache.__index = Cache

function M.new(max_entries, max_bytes)
  return setmetatable({
    max_entries = max_entries or 0,
    max_bytes = max_bytes or 0,
    bytes = 0,
    head = nil,
    tail = nil,
    by_id = {},
    hits = 0,
    misses = 0,
    inserts = 0,
    evictions = 0,
    entries = 0,
  }, Cache)
end

function Cache:get(id)
  local node = self.by_id[id]
  if node == nil then
    self.misses = self.misses + 1
    return nil, false
  end
  self.hits = self.hits + 1
  self:move_front(node)
  return node.value, true
end

function Cache:move_front(node)
  if self.head == node then
    return
  end
  if node.prev then node.prev.next = node.next end
  if node.next then node.next.prev = node.prev end
  if self.tail == node then self.tail = node.prev end
  node.prev = nil
  node.next = self.head
  if self.head then self.head.prev = node end
  self.head = node
  if self.tail == nil then self.tail = node end
end

function Cache:push_front(id, value, bytes)
  local node = { id = id, value = value, bytes = bytes, prev = nil, next = self.head }
  if self.head then self.head.prev = node end
  self.head = node
  if self.tail == nil then self.tail = node end
  self.by_id[id] = node
  self.bytes = self.bytes + bytes
  self.entries = self.entries + 1
  return node
end

function Cache:put(id, value, bytes)
  local node = self.by_id[id]
  if node then
    self:move_front(node)
    self.bytes = self.bytes - node.bytes + bytes
    node.value = value
    node.bytes = bytes
    self.inserts = self.inserts + 1
    return
  end
  self:push_front(id, value, bytes)
  self.inserts = self.inserts + 1
  while (self.max_entries > 0 and self.entries > self.max_entries)
    or (self.max_bytes > 0 and self.bytes > self.max_bytes) do
    self:evict_back()
  end
end

function Cache:evict_back()
  local node = self.tail
  if node == nil then
    return
  end
  if node.prev then node.prev.next = node.next end
  self.tail = node.prev
  if self.tail then self.tail.next = nil end
  if self.head == node then self.head = nil end
  self.by_id[node.id] = nil
  self.bytes = self.bytes - node.bytes
  self.entries = self.entries - 1
  self.evictions = self.evictions + 1
end

function Cache:drop(id)
  local node = self.by_id[id]
  if node == nil then
    return
  end
  if node.prev then node.prev.next = node.next end
  if node.next then node.next.prev = node.prev end
  if self.head == node then self.head = node.next end
  if self.tail == node then self.tail = node.prev end
  self.by_id[id] = nil
  self.bytes = self.bytes - node.bytes
  self.entries = self.entries - 1
end

function Cache:clear()
  self.head = nil
  self.tail = nil
  self.by_id = {}
  self.bytes = 0
  self.entries = 0
end

function Cache:size()
  return self.entries
end

function Cache:stats()
  return {
    hits = self.hits,
    misses = self.misses,
    inserts = self.inserts,
    evictions = self.evictions,
    entries = self.entries,
    bytes = self.bytes,
  }
end

return M
-- In-place iterative radix-2 FFT (arrays are 1-based, length a power of two).
return function(re, im)
  local n = #re; local j = 1
  for i = 1, n - 1 do
    if i < j then re[i], re[j] = re[j], re[i]; im[i], im[j] = im[j], im[i] end
    local m = n / 2
    while m >= 1 and j > m do j = j - m; m = m / 2 end
    j = j + m
  end
  local len = 2
  while len <= n do
    local ang = -2 * math.pi / len; local wr, wi = math.cos(ang), math.sin(ang)
    for i = 1, n, len do
      local cr, ci = 1, 0
      for k = 0, len / 2 - 1 do
        local a, b = i + k, i + k + len / 2
        local tr = re[b] * cr - im[b] * ci; local ti = re[b] * ci + im[b] * cr
        re[b], im[b] = re[a] - tr, im[a] - ti
        re[a], im[a] = re[a] + tr, im[a] + ti
        cr, ci = cr * wr - ci * wi, cr * wi + ci * wr
      end
    end
    len = len * 2
  end
end

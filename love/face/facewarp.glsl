// Talking Me face warp, ported 1:1 from talking-face/index.html (v7.2) to LÖVE's shader language.
// NOT compiled/run in LÖVE yet. All positions are in PHOTO PIXELS (not 0..1).
// Draw: a Mesh quad of the card size with UVs 0..1, shader:send("T", photoImage), send S, C, M, J, E1, E2, BR, BW each frame.
//   S  = photo size (w, h)              C  = crop rect in photo px (x, y, w, h)
//   M  = mouth x, lip-line y, mouth width, corner y
//   J  = opening px (0.5*mw*open), wide*open (-1 oo .. 1 ee), chinY - 0.15*mw, min(photoH + mw, chinY + max(0.9*mw, 1.1*mw*open))
//   E1/E2 = eye x, y, eye width, eye height     BR = blink 0..1, brow lift px, cheek lift (0.035*mw*open), eye distance
//   BW = brow1 x,y, brow2 x,y
uniform Image T; uniform vec2 S; uniform vec4 C;
uniform vec4 M;   // mouth x, lip-line y (middle), mouth width, corner y
uniform vec4 J;   // opening px, wide(-1 round..1 wide), chin y, fixed y below chin
uniform vec4 E1; uniform vec4 E2; // eye x, y, width, height
uniform vec4 BR;  // blink 0..1, brow lift px, cheek lift px, eye distance
uniform vec4 BW;  // brow1 x,y, brow2 x,y
float sq(float a){ return a*a; }
float win(float u, float k){ u = clamp(u, -1.0, 1.0); return pow(max(0.0, 0.5 + 0.5*cos(3.14159265*u)), k); }
float lineY(float x){ float u = min(1.0, abs((x - M.x)/(M.z*0.5))); return M.y + (M.w - M.y)*u*u; }
float eyeY(vec2 p, vec4 e, float c, inout float lash){
  float u = (p.x - e.x)/(e.z*0.62);
  if (abs(u) >= 1.0 || c <= 0.002) return p.y;
  float s = sqrt(1.0 - u*u), hh = e.w*0.5;
  float top0 = e.y - hh*s*1.08, bot0 = e.y + hh*s*0.92;
  float lid = top0 + c*(bot0 - top0);
  float tt = top0 - hh*1.5*s - 1.0;
  lash += c*s*0.6*exp(-sq((p.y - lid)/max(hh*0.13, 0.8)));
  if (p.y > tt && p.y < lid) return tt + (p.y - tt)*(top0 - tt)/max(lid - tt, 0.001);
  return p.y;
}
vec4 effect(vec4 color, Image unused, vec2 v, vec2 sc){
  vec2 p = C.xy + v*C.zw;   // LÖVE: texture coords already run top-down
  vec2 q = p; float lash = 0.0;
  // blinks: upper lid skin slides down over the eye
  float y1 = eyeY(p, E1, BR.x, lash);
  float y2 = eyeY(vec2(p.x, y1), E2, BR.x, lash);
  q.y = y2;
  // brows lift a little
  float d = BR.w;
  float g1 = exp(-sq((p.x - BW.x)/(d*0.32)) - sq((p.y - BW.y)/(d*0.2)));
  float g2 = exp(-sq((p.x - BW.z)/(d*0.32)) - sq((p.y - BW.w)/(d*0.2)));
  q.y += BR.y*(g1 + g2);
  // cheeks rise a touch when talking
  float gc = exp(-sq((p.x - (M.x - M.z*0.95))/(M.z*0.6)) - sq((p.y - (M.y - M.z*0.55))/(M.z*0.5)))
           + exp(-sq((p.x - (M.x + M.z*0.95))/(M.z*0.6)) - sq((p.y - (M.y - M.z*0.55))/(M.z*0.5)));
  q.y += BR.z*gc;
  // lip shape: wide (ee) or round (oo)
  float gm = exp(-sq((p.x - M.x)/(M.z*0.9)) - sq((p.y - M.y)/(M.z*0.6)));
  q.x = M.x + (q.x - M.x)*(1.0 - J.y*0.1*gm);
  vec3 cav = vec3(0.0); float cavA = 0.0, rim = 0.0;
  float D = J.x;
  if (D > 0.25){
    float x = q.x, y = q.y, L = lineY(x);
    float wM = win((x - M.x)/(M.z*0.7), 1.25), wJ = win((x - M.x)/(M.z*1.4), 1.0);
    float up = D*0.18*wM, gap = D*wM;
    float Tp = L - up, Bt = L + gap;
    // lower lip + jaw + chin move down together, fading out below the chin (neck stays joined)
    float s = y - gap;
    for (int i = 0; i < 5; i++){
      float t = smoothstep(L, L + M.z*0.45, s);
      float w = mix(wM, wJ, t);
      s = y - D*w*(1.0 - smoothstep(J.z, J.w, s));
    }
    // upper lip lifts slightly
    float su = y + up;
    for (int i = 0; i < 4; i++){ su = y + up*smoothstep(L - M.z*0.5, L, su); }
    float h = Bt - Tp, soft = clamp(h*0.28, 0.7, 3.5);
    if (y >= Bt) { q.y = max(s, L + 0.5); rim = exp(-sq((y - Bt)/max(soft*1.6, 1.0)))*wM; }
    else if (y <= Tp) { q.y = min(su, L - 0.5); rim = exp(-sq((Tp - y)/max(soft*1.6, 1.0)))*wM; }
    else {
      q.y = (y < (Tp + Bt)*0.5) ? L - 1.0 : L + 1.0;
      cavA = smoothstep(Tp, Tp + soft, y)*(1.0 - smoothstep(Bt - soft, Bt, y));
      float ty = clamp((y - Tp)/max(h, 0.001), 0.0, 1.0);
      float cx = (x - M.x)/(M.z*0.5);
      vec3 dark = mix(vec3(0.16, 0.04, 0.05), vec3(0.30, 0.08, 0.10), smoothstep(0.0, 1.0, ty));
      dark *= mix(0.55, 1.0, wM);                                    // darker toward the corners
      float tv = (ty - 0.95)/0.55; float tong = 1.0 - smoothstep(0.55, 1.0, sqrt(cx*cx*1.6 + tv*tv));
      dark = mix(dark, vec3(0.62, 0.27, 0.30), tong*0.8*smoothstep(5.0, 14.0, h));
      float th = clamp(h*0.2, 0.0, M.z*0.075);
      float teeth = (1.0 - smoothstep(Tp + th*0.5, Tp + th, y))*(1.0 - smoothstep(0.45, 0.75, abs(cx)))*smoothstep(8.0, 18.0, h);
      dark = mix(dark, vec3(0.86, 0.83, 0.78), teeth*0.55);
      cav = dark;
    }
  }
  vec4 col = Texel(T, clamp(q/S, vec2(0.0), vec2(1.0)));
  col.rgb *= 1.0 - rim*0.22;
  col.rgb = mix(col.rgb, cav, cavA);
  col.rgb *= 1.0 - min(lash, 0.75);
  return vec4(col.rgb, 1.0);
}

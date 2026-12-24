;@Ahk2Exe-SetDescription Grabadora Moderna
;@Ahk2Exe-SetProductName Grabadora Moderna
;@Ahk2Exe-SetCompanyName EsqueletonBX
;@Ahk2Exe-SetCopyright © 2026 EsqueletonBX
;@Ahk2Exe-SetFileVersion 1.3.0
;@Ahk2Exe-SetProductVersion 1.3.0
;@Ahk2Exe-SetOrigFilename GrabadoraModerna.exe

#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
#DllLoad gdiplus
#DllLoad dwmapi
#DllLoad winmm
; ══════════════════════════════════════════════════════════════════
;  GRABADORA MODERNA  ·  AutoHotkey v2.0.35
;  Graba el micrófono y el sonido de la PC. Un solo archivo, sin librerías externas.
;  Temas: Mica · Mica Alt · Acrílico · Sólido · HyperGlass
;
;  Índice:  Gfx (dibujo) · Tema (colores y materiales) · Papel (vidrio) · Ed (campos) ·
;           WavEsc y Wav (archivos) · MF, Decod y Codif (formatos) · Canal y Grab (grabar) ·
;           Repro (escuchar) · App
; ══════════════════════════════════════════════════════════════════
KeyHistory(0)
ListLines(0)
App.Start()
Critical("Off")

; ══════════════════════════ DIBUJO (GDI+) ═════════════════════════════
class Gfx {
    static hdc := 0, hbm := 0, viejo := 0, bmp := 0, g := 0, esc := 1
    static pinceles := Map(), lapices := Map(), fuentes := Map(), formatos := Map()
    static fam := Map(), iconos := Map(), letra := "Nítido"
    static x1 := -1e9, y1 := -1e9, x2 := 1e9, y2 := 1e9     ; zona que se está redibujando
    static Fuera(x, y, w, h) => x > this.x2 || y > this.y2 || x + w < this.x1 || y + h < this.y1
    static Zona(z := 0) {
        this.x1 := z ? z[1] : -1e9, this.y1 := z ? z[2] : -1e9, this.x2 := z ? z[1] + z[3] : 1e9, this.y2 := z ? z[2] + z[4] : 1e9
    }

    static Init() {
        si := Buffer(24, 0), NumPut("uint", 1, si)
        DllCall("gdiplus\GdiplusStartup", "ptr*", &t := 0, "ptr", si, "ptr", 0)
        this.fam["n"] := this.Familia(["Segoe UI", "Tahoma", "Arial"], &h)
        this.fam["s"] := this.Familia(["Segoe UI Semibold"], &h)
        this.fam["l"] := this.Familia(["Segoe UI", "Tahoma", "Arial"], &h2)
        this.fam["m"] := this.Familia(["Cascadia Mono", "Consolas", "DejaVu Sans Mono", "Courier New"], &h2)
        this.negrita := !this.fam["s"]
        if this.negrita
            this.fam["s"] := this.fam["n"]
        SetTimer(ObjBindMethod(this, "Recorta"), -6000)    ; ya arrancó: lo que usó para abrirse se lo devuelve a Windows
    }
    ; Devuelve a Windows la memoria que el programa ya no está usando (la de arrancar, la de una pantalla que
    ; se cerró). No pierde nada: si vuelve a necesitar algo, Windows se lo da al instante
    static Recorta(*) => DllCall("psapi\EmptyWorkingSet", "ptr", -1)
    static Familia(lista, &hay) {
        for n in lista
            if !DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", n, "ptr", 0, "ptr*", &f := 0) && f {
                hay := true
                return f
            }
        hay := false
        if (lista.Length > 2)
            DllCall("gdiplus\GdipGetGenericFontFamilySansSerif", "ptr*", &f := 0)
        return lista.Length > 2 ? f : 0
    }
    static Lienzo(pw, ph) {
        if this.g {
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", this.g), DllCall("gdiplus\GdipDisposeImage", "ptr", this.bmp)
            DllCall("SelectObject", "ptr", this.hdc, "ptr", this.viejo), DllCall("DeleteObject", "ptr", this.hbm)
            DllCall("DeleteDC", "ptr", this.hdc)
        }
        bi := Buffer(40, 0)
        NumPut("uint", 40, "int", pw, "int", -ph, "ushort", 1, "ushort", 32, bi)
        this.hdc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        this.hbm := DllCall("CreateDIBSection", "ptr", this.hdc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        this.viejo := DllCall("SelectObject", "ptr", this.hdc, "ptr", this.hbm, "ptr")
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", pw, "int", ph, "int", pw * 4, "int", 0xE200B, "ptr", bits, "ptr*", &b := 0)
        this.bmp := b, this.w := pw, this.h := ph
        this.Contexto(b)
    }
    static Contexto(b) {
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", b, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", g, "int", this.Suavizado())
        DllCall("gdiplus\GdipScaleWorldTransform", "ptr", g, "float", this.esc, "float", this.esc, "int", 0)
        this.g := g
    }
    ; ¿el botón principal del mouse está apretado ahora mismo? Pregunta al mouse directamente:
    ; GetKeyState contesta según el último aviso leído, y si el de «soltó» se perdió, sigue diciendo que sí
    static BotonAbajo() => DllCall("GetAsyncKeyState", "int", DllCall("GetSystemMetrics", "int", 23) ? 2 : 1, "short") < 0
    static Seccion(pw, ph, &hb, &bits) {                    ; superficie de 32 bits con su propio DC
        bi := Buffer(40, 0), NumPut("uint", 40, "int", pw, "int", -ph, "ushort", 1, "ushort", 32, bi)
        dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        hb := DllCall("CreateDIBSection", "ptr", dc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        DllCall("SelectObject", "ptr", dc, "ptr", hb)
        return dc
    }
    ; copia directa de una zona entre el lienzo y otra superficie (guarda = del lienzo hacia afuera)
    static Trae(dc, z, guarda := false) {
        DllCall("gdiplus\GdipFlush", "ptr", this.g, "int", 1), k := this.esc
        x := Max(0, Floor(z[1] * k)), y := Max(0, Floor(z[2] * k)), w := Min(this.w, Ceil((z[1] + z[3]) * k)) - x, h := Min(this.h, Ceil((z[2] + z[4]) * k)) - y
        DllCall("BitBlt", "ptr", guarda ? dc : this.hdc, "int", x, "int", y, "int", w, "int", h, "ptr", guarda ? this.hdc : dc, "int", x, "int", y, "uint", 0xCC0020)
        DllCall("GdiFlush")
    }
    ; 5: ClearType, el más nítido, solo sobre fondo opaco · 3: ajustado a los píxeles · 4: suave
    static Suavizado() => this.letra = "Suave" ? 4 : Tema.opaco ? 5 : 3
    static Limpia(c) => DllCall("gdiplus\GdipGraphicsClear", "ptr", this.g, "uint", c)
    static Pincel(c) {
        if this.pinceles.Has(c)
            return this.pinceles[c]
        if (this.pinceles.Count > 400) {
            for , p in this.pinceles
                DllCall("gdiplus\GdipDeleteBrush", "ptr", p)
            this.pinceles.Clear()
        }
        DllCall("gdiplus\GdipCreateSolidFill", "uint", c, "ptr*", &p := 0)
        return this.pinceles[c] := p
    }
    static Lapiz(c, t) {
        k := c "|" t
        if this.lapices.Has(k)
            return this.lapices[k]
        if (this.lapices.Count > 400) {
            for , p in this.lapices
                DllCall("gdiplus\GdipDeletePen", "ptr", p)
            this.lapices.Clear()
        }
        DllCall("gdiplus\GdipCreatePen1", "uint", c, "float", t, "int", 2, "ptr*", &p := 0)
        DllCall("gdiplus\GdipSetPenLineCap197819", "ptr", p, "int", 2, "int", 2, "int", 0)
        DllCall("gdiplus\GdipSetPenLineJoin", "ptr", p, "int", 2)
        return this.lapices[k] := p
    }
    static Camino(x, y, w, h, r) {
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &p := 0)
        if (Tema.redondo && r >= 4 && r <= 7)               ; controles más redondos; el borde de la ventana (8, o 7,4 con el grosor) queda
            r *= 1.75                                       ; igual, para que coincida con la esquina que pone Windows
        r := Min(r, w / 2, h / 2)
        if (r <= 0)
            DllCall("gdiplus\GdipAddPathRectangle", "ptr", p, "float", x, "float", y, "float", w, "float", h)
        else {
            d := r * 2
            for q in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
                DllCall("gdiplus\GdipAddPathArc", "ptr", p, "float", q[1], "float", q[2], "float", d, "float", d, "float", q[3], "float", 90)
            DllCall("gdiplus\GdipClosePathFigure", "ptr", p)
        }
        return p
    }
    static Caja(x, y, w, h, r, c) {
        if (w <= 0 || h <= 0 || !(c >> 24) || this.Fuera(x, y, w, h))
            return
        p := this.Camino(x, y, w, h, r)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", this.Pincel(c), "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p)
    }
    static Borde(x, y, w, h, r, c, t := 1) {
        if this.Fuera(x, y, w, h)
            return
        p := this.Camino(x + t / 2, y + t / 2, w - t, h - t, r - t / 2)
        if (Tema.redondo && c = Tema.P.borde && h > 8) {    ; borde de vidrio: más claro arriba, casi nada abajo
            d := Tema.P.oscuro
            DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", this.RectF(x, y - 1, w, h + 2), "uint", d ? 0x4CFFFFFF : 0xE6FFFFFF, "uint", d ? 0x0CFFFFFF : 0x26FFFFFF, "int", 1, "int", 0, "ptr*", &b := 0)
            DllCall("gdiplus\GdipCreatePen2", "ptr", b, "float", t, "int", 2, "ptr*", &pn := 0)
            DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", pn, "ptr", p)
            DllCall("gdiplus\GdipDeletePen", "ptr", pn), DllCall("gdiplus\GdipDeleteBrush", "ptr", b)
        } else
            DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p)
    }
    ; degradado lineal vertical (vert) u horizontal
    static Degrade(x, y, w, h, r, c1, c2, modo := 1) {
        rc := this.RectF(x - 1, y - 1, w + 2, h + 2)
        DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", rc, "uint", c1, "uint", c2, "int", modo, "int", 0, "ptr*", &b := 0)
        p := this.Camino(x, y, w, h, r)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", b, "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p), DllCall("gdiplus\GdipDeleteBrush", "ptr", b)
    }
    static RectF(x, y, w, h) {
        b := Buffer(16), NumPut("float", x, "float", y, "float", w, "float", h, b)
        return b
    }
    static Linea(x1, y1, x2, y2, c, t := 1) => DllCall("gdiplus\GdipDrawLine", "ptr", this.g, "ptr", this.Lapiz(c, t)
        , "float", x1, "float", y1, "float", x2, "float", y2)
    static Curva(pts, c, t) {                       ; pts: [x1, y1, x2, y2, ...]
        n := pts.Length // 2
        if (n < 2)
            return
        b := Buffer(n * 8)
        for v in pts
            NumPut("float", v, b, (A_Index - 1) * 4)
        DllCall("gdiplus\GdipDrawLines", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", b, "int", n)
    }
    static Punto(cx, cy, r, c) => DllCall("gdiplus\GdipFillEllipse", "ptr", this.g, "ptr", this.Pincel(c)
        , "float", cx - r, "float", cy - r, "float", r * 2, "float", r * 2)
    static Aro(cx, cy, r, c, t) => DllCall("gdiplus\GdipDrawEllipse", "ptr", this.g, "ptr", this.Lapiz(c, t)
        , "float", cx - r, "float", cy - r, "float", r * 2, "float", r * 2)
    ; lo que cae fuera del recorte ni se intenta dibujar
    static Plano(x, y, w, h, c) {                           ; rectángulo sin redondear, el más rápido
        if !this.Fuera(x, y, w, h)
            DllCall("gdiplus\GdipFillRectangle", "ptr", this.g, "ptr", this.Pincel(c), "float", x, "float", y, "float", w, "float", h)
    }
    static Poli(pts, c) {                                   ; figura rellena
        b := Buffer(pts.Length * 4)
        for v in pts
            NumPut("float", v, b, (A_Index - 1) * 4)
        DllCall("gdiplus\GdipFillPolygon", "ptr", this.g, "ptr", this.Pincel(c), "ptr", b, "int", pts.Length // 2, "int", 0)
    }
    static Recorte(x, y, w, h) => (this.x1 := x, this.y1 := y, this.x2 := x + w, this.y2 := y + h, DllCall("gdiplus\GdipSetClipRect", "ptr", this.g, "float", x, "float", y, "float", w, "float", h, "int", 0))
    static SinRecorte() => (this.Zona(), DllCall("gdiplus\GdipResetClip", "ptr", this.g))

    static Fuente(tam, f) {
        k := tam "|" f
        if this.fuentes.Has(k)
            return this.fuentes[k]
        DllCall("gdiplus\GdipCreateFont", "ptr", this.fam[f], "float", tam, "int", f = "s" && this.negrita ? 1 : 0, "int", 2, "ptr*", &h := 0)
        return this.fuentes[k] := h
    }
    static Formato(al, corta) {
        k := al * 2 + corta
        if this.formatos.Has(k)
            return this.formatos[k]
        DllCall("gdiplus\GdipStringFormatGetGenericTypographic", "ptr*", &g := 0)
        DllCall("gdiplus\GdipCloneStringFormat", "ptr", g, "ptr*", &f := 0)
        DllCall("gdiplus\GdipSetStringFormatFlags", "ptr", f, "int", 0x5804)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", f, "int", al)
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", f, "int", 1)
        DllCall("gdiplus\GdipSetStringFormatTrimming", "ptr", f, "int", corta ? 3 : 0)
        return this.formatos[k] := f
    }
    ; al: 0 izquierda, 1 centro, 2 derecha.  f: n normal, s seminegrita, l grande, m monoespaciada
    static Texto(t, x, y, w, h, tam, c, al := 0, f := "n", corta := false) => this.TextoC(Tr(t), x, y, w, h, tam, c, al, f, corta)
    static TextoC(t, x, y, w, h, tam, c, al := 0, f := "n", corta := false) {
        if (t = "" || this.Fuera(x, y, w, h))
            return
        DllCall("gdiplus\GdipDrawString", "ptr", this.g, "wstr", t, "int", -1, "ptr", this.Fuente(tam, f)
            , "ptr", this.RectF(x, y, w, h), "ptr", this.Formato(al, corta), "ptr", this.Pincel(c))
    }
    static Mide(t, tam, f := "n") => this.MideC(Tr(t), tam, f)
    static MideC(t, tam, f := "n") {
        if (t = "")
            return 0
        r := Buffer(16, 0)
        DllCall("gdiplus\GdipMeasureString", "ptr", this.g, "wstr", t, "int", -1, "ptr", this.Fuente(tam, f)
            , "ptr", this.RectF(0, 0, 0, 0), "ptr", this.Formato(0, false), "ptr", r, "ptr", 0, "ptr", 0)
        return NumGet(r, 8, "float")
    }

    ; ── Iconos de línea en una grilla de 24×24 ─────────────────────────
    ; P polilínea · C círculo · D punto · R rectángulo redondeado · A arco
    static dib := Map(
        "ajus", "P 3 7 13 7|P 19 7 21 7|C 16 7 2.6|P 3 17 5 17|P 11 17 21 17|C 8 17 2.6",
        "min", "P 5 12 19 12",
        "maxi", "R 5 5 14 14 2",
        "rest", "R 4 8 12 12 2|P 9 4.5 17.5 4.5 19.5 6.5 19.5 15",
        "cerrar", "P 6 6 18 18|P 18 6 6 18",
        "ok", "P 4 12.5 9.5 18 20 6.5",
        "abajo", "P 7 9.5 12 14.5 17 9.5",
        "combo", "P 8 9 12 5 16 9|P 8 15 12 19 16 15",
        "lupa", "C 10.5 10.5 6.5|P 15.5 15.5 21 21",
        "orden", "P 4 6 20 6|P 4 12 15 12|P 4 18 10 18",
        "mic", "R 8.5 2.5 7 12 3.5|P 5 11 5.4 13.6 7 16 9.5 17.6 12 18 14.5 17.6 17 16 18.6 13.6 19 11|P 12 18 12 21.5",
        "pc", "P 3 9.5 6.5 9.5 11.5 5 11.5 19 6.5 14.5 3 14.5 3 9.5|P 15 9 16.3 10.4 16.6 12 16.3 13.6 15 15|P 17.8 6 20 8.8 20.6 12 20 15.2 17.8 18",
        "mudo", "P 3 9.5 6.5 9.5 11.5 5 11.5 19 6.5 14.5 3 14.5 3 9.5|P 15.5 9.5 20.5 14.5|P 20.5 9.5 15.5 14.5",
        "dos", "R 4 2.5 6 10 3|P 1.5 9.5 2.2 12.5 4.4 14.6 7 15.2 9.6 14.6 11.8 12.5 12.5 9.5|P 7 15.2 7 19|P 14 14.5 16 14.5 19 12 19 21 16 18.5 14 18.5 14 14.5|P 21.4 14.4 22.2 16.5 21.4 18.6",
        "marca", "P 6 21 6 4|P 6 4.5 18 4.5 15 8.8 18 13 6 13",
        "tijera", "C 6 6.5 2.8|C 6 17.5 2.8|P 8.3 8.2 20 17.5|P 8.3 15.8 20 6.5",
        "copiar", "R 8 8 12 12.5 2|P 5.5 15.5 4 15.5 4 4 15.5 4 15.5 5.5",
        "carpeta", "P 3 6 3 19 21 19 21 8 11.5 8 9.5 5.5 3 5.5 3 7",
        "borrar", "P 4 6.5 20 6.5|P 9 6.5 9.5 3.8 14.5 3.8 15 6.5|P 6 6.5 7 20.5 17 20.5 18 6.5|P 10 10.5 10.3 16.8|P 14 10.5 13.7 16.8",
        "puntos", "D 5 12 1.7|D 12 12 1.7|D 19 12 1.7",
        "lapiz", "P 4 20 5 15.5 16 4.5 19.5 8 8.5 19 4 20|P 13.8 6.8 17.2 10.2",
        "atras", "P 12 6 6 12 12 18|P 19 6 13 12 19 18",
        "adelante", "P 12 6 18 12 12 18|P 5 6 11 12 5 18",
        "ant", "P 6 5 6 19|P 18 5.5 9.5 12 18 18.5 18 5.5",
        "sig", "P 18 5 18 19|P 6 5.5 14.5 12 6 18.5 6 5.5")
    static Icono(n, x, y, tam, c, t := 1.6) {
        if this.Fuera(x, y, tam, tam)
            return
        if !this.iconos.Has(n) {
            r := []
            loop parse this.dib[n], "|"
                r.Push(StrSplit(A_LoopField, " "))
            this.iconos[n] := r
        }
        k := tam / 24
        for q in this.iconos[n]
            switch q[1] {
                case "P":
                    pts := []
                    loop q.Length - 1
                        pts.Push((A_Index & 1 ? x : y) + q[A_Index + 1] * k)
                    this.Curva(pts, c, t)
                case "C": this.Aro(x + q[2] * k, y + q[3] * k, q[4] * k, c, t)
                case "D": this.Punto(x + q[2] * k, y + q[3] * k, q[4] * k, c)
                case "R":
                    p := this.Camino(x + q[2] * k, y + q[3] * k, q[4] * k, q[5] * k, q[6] * k)
                    DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", p)
                    DllCall("gdiplus\GdipDeletePath", "ptr", p)
            }
    }
}

; ══════════════════════════ TEMA Y MATERIALES ═════════════════════════
class Tema {
    static materiales := ["Mica", "Mica Alt", "Acrílico", "Sólido", "HyperGlass"]
    static material := "Acrílico", modo := "Sistema", acento := "Sistema"
    static colores := Map("Celeste", [0x60CDFF, 0x005FB8], "Menta", [0x6CD9B0, 0x0B7A55], "Violeta", [0xC4A7FF, 0x6B3FC4]
        , "Rosa", [0xFF9CC8, 0xB8306F], "Naranja", [0xFFB26B, 0xB0530A], "Rojo", [0xFF99A4, 0xC42B1C], "Amarillo", [0xF9D65C, 0x7A5C00])
    static ordenCol := ["Sistema", "Celeste", "Menta", "Violeta", "Rosa", "Naranja", "Rojo", "Amarillo"]
    static P := {}, opaco := false, falso := false, motor := "Automático", falla := false, intens := "Normal", plano := false, tono := "Predeterminado", tonos := ["Predeterminado", "Grafito"]
    ; HyperGlass: los mismos ajustes que rustyfiles, de 0 a 100
    static vivo := true, escarcha := 52, tinte := 50, refraccion := 67, saturacion := 62, capa := 50, refMax := true, congela := true, vidrioWin := true, redondo := false
    ; los mismos valores de fábrica que rustyfiles
    static vidrioD := Map("escarcha", 52, "tinte", 50, "refraccion", 67, "saturacion", 62, "capa", 50), vidrioL := Map("vivo", 1, "refMax", 1, "congela", 1, "vidrioWin", 1)
    static LeeVidrio(L) {                                   ; L: (clave, valor si no está) => valor guardado
        for k, d in this.vidrioD
            try this.%k% := Max(0, Min(100, Integer(L(k, d))))
        for k, d in this.vidrioL
            this.%k% := L(k, d) = 1
    }
    static GuardaVidrio(d) {                                ; agrega al mapa de config lo del vidrio
        for k in this.vidrioD
            d[k] := this.%k%
        for k in this.vidrioL
            d[k] := this.%k% ? 1 : 0
    }

    static Col(rgb, a) => (Round(a * 255) << 24) | rgb
    static Mezcla(c1, c2, t) {
        r := 0
        for sh in [24, 16, 8, 0]
            a := c1 >> sh & 255, b := c2 >> sh & 255, r |= Round(a + (b - a) * t) << sh
        return r
    }
    static EsOscuro() {
        if (this.modo != "Sistema")
            return this.modo = "Oscuro"
        return !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 0)
    }
    static Acentos() {
        if (this.acento != "Sistema")
            return this.colores[this.acento]
        try {
            h := RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent", "AccentPalette")
            if (StrLen(h) >= 40)
                return [Integer("0x" SubStr(h, 9, 6)), Integer("0x" SubStr(h, 33, 6))]
        }
        return this.colores["Celeste"]
    }
    static Arma() {
        d := this.EsOscuro(), ac := this.Acentos()[d ? 1 : 2]
        C := ObjBindMethod(this, "Col"), t := d ? 0xFFFFFF : 0
        vidrio := this.material = "HyperGlass"
        this.redondo := vidrio && !this.plano               ; HyperGlass: controles más redondos y con borde de vidrio
        lum := (0.299 * (ac >> 16 & 255) + 0.587 * (ac >> 8 & 255) + 0.114 * (ac & 255))
        it := this.intens = "Más transparente" ? 0.55 : this.intens = "Más opaco" ? 1.6 : 1
        cp := this.capa / 100
        ; tonos lisos oscuros: ventana, panel y menús. Los mismos que usa rustyfiles cuando Windows no muestra la transparencia
        liso := this.tono = "Grafito" ? [0xFF202226, 0xFF1A1C1F, 0xFF2A2C2F] : this.plano && this.material = "Acrílico" ? [0xFF2D2D2D, 0xFF222222, 0xFF2F2F2F] : [0xFF202020, 0xFF1B1B1B, 0xFF2C2C2C]
        this.P := {
            oscuro: d,
            fondo: this.plano ? (d ? liso[1] : 0xFFEEF1F5) : C(d ? (this.tono = "Grafito" ? 0x202226 : 0x202020) : 0xF3F3F3, Min(0.95, it * (vidrio ? (this.win ? this.tinte / 100 * 0.4 : (d ? 0.32 : 0.44) * this.capa / 100) : d ? 0.40 : 0.30))),
            panel: this.plano ? (d ? liso[2] : 0xFFFAFBFD) : C(d ? 0x141414 : 0xFFFFFF, Min(0.95, it * (vidrio ? 0.80 * this.capa / 100 : d ? 0.45 : 0.50))),
            hoja: d ? liso[2] : 0xFFFBFCFD,
            tarjeta: d ? liso[3] : 0xFFF9F9F9,
            borde: C(t, d ? 0.08 : 0.09), divisor: C(t, 0.07),
            texto: C(t, d ? 0.97 : 0.92), texto2: C(t, d ? 0.82 : 0.70), texto3: C(t, d ? 0.60 : 0.55),
            sobre: C(t, d ? 0.07 : 0.045), aprieta: C(t, d ? 0.12 : 0.08), sel: C(t, d ? 0.09 : 0.065),
            ; HyperGlass: la capa de superficie decide cuánto tapan el vidrio las tarjetas, los botones y los campos
            num: vidrio && !this.plano ? (d ? C(0x3C3C3C, 0.08 + cp * 0.72) : C(0xFFFFFF, 0.25 + cp * 0.65)) : d ? C(0xFFFFFF, 0.085) : C(0xFFFFFF, 0.78),
            fun: vidrio && !this.plano ? (d ? C(0x2C2C2C, cp * 0.75) : C(0xFFFFFF, 0.10 + cp * 0.70)) : d ? C(0xFFFFFF, 0.042) : C(0xFFFFFF, 0.40),
            campo: vidrio && !this.plano ? (d ? C(0x161616, 0.10 + cp * 0.65) : C(0xFFFFFF, 0.30 + cp * 0.60)) : d ? C(0, 0.24) : C(0xFFFFFF, 0.75),
            acento: C(ac, 1), acento2: C(ac, d ? 0.20 : 0.14), acSel: C(ac, 0.35),
            enAcento: lum > 145 ? C(0, 0.90) : 0xFFFFFFFF, peligro: d ? 0xFFFF99A4 : 0xFFC42B1C
        }
    }
    static Dwm(h, atr, v) {
        try return DllCall("dwmapi\DwmSetWindowAttribute", "ptr", h, "int", atr, "uint*", v, "int", 4, "int")
        return -1
    }
    static win := false, porque := ""
    static UsaWindows() => this.material = "HyperGlass" && this.win
    static SinTransp() => !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 1)
    static Aplica(h) {
        comp := Integer(StrSplit(A_OSVersion, ".")[3]), m := this.material
        ; Igual que RustyFiles: si Windows no muestra transparencias, todos menos HyperGlass usan el mismo tono liso
        this.plano := m = "Sólido" || m != "HyperGlass" && this.motor = "Automático" && (this.falla || this.SinTransp() || comp < (m = "Acrílico" ? 22621 : 22000))
        if (m = "Acrílico" && this.motor = "Automático")   ; igual que en rustyfiles: el acrílico es un gris liso, sin nada atrás
            this.plano := true
        ; HyperGlass con el motor de Windows: el desenfoque lo pone Windows, con la placa de video. En Windows 11 22H2
        ; o más nuevo, su acrílico; antes, el de Windows 10 si este programa lo tiene. Si no, el vidrio propio
        this.win := m = "HyperGlass" && this.vidrioWin && this.motor = "Automático" && !this.SinTransp() && (comp >= 22621 || comp >= 17134 && this.HasMethod("Compo"))
        this.porque := !this.vidrioWin ? "" : this.win ? (comp >= 22621 ? "Acrílico de Windows 11 (compilación " comp ")" : "Acrílico de Windows 10 (compilación " comp ")")
            : this.SinTransp() ? "Los efectos de transparencia de Windows están apagados: se usa el propio"
            : this.motor != "Automático" ? "El origen del efecto no está en Automático: se usa el propio"
            : "Esta versión de Windows (compilación " comp ") no lo tiene: se usa el propio"
        this.Arma(), d := this.P.oscuro
        this.Dwm(h, 20, d), this.Dwm(h, 33, 2)              ; barra oscura, esquinas redondeadas
        this.Dwm(h, 35, 0xFFFFFFFE)                         ; sin el color de acento de Windows en la franja del título
        this.Dwm(h, 34, m = "HyperGlass" ? 0xFFFFFFFE : 0xFFFFFFFF)     ; HyperGlass: sin el borde fino de Windows, el programa dibuja el suyo
        this.opaco := this.plano
        tipo := m = "Mica" ? 2 : m = "Acrílico" ? 3 : m = "Mica Alt" ? 4 : 1
        entera := false
        ; HyperGlass con el motor de Windows: el desenfoque lo pone Windows (con la placa de video). Si Windows
        ; no muestra transparencias, o es muy viejo, usa el vidrio propio
        this.falso := m != "Sólido" && (this.motor = "Fondo de pantalla" || this.motor = "Automático" && m = "HyperGlass" && !this.win)
        if (this.falso || this.plano)
            tipo := 0, m := ""
        if (this.win && comp >= 22621)                      ; Windows 11: su propio acrílico, detrás de toda la ventana
            this.Dwm(h, 38, 3), entera := true
        else if (tipo > 1 && comp >= 22621)                      ; Windows 11 22H2 o posterior
            this.Dwm(h, 38, tipo), entera := true
        else {
            if (comp >= 22621)
                this.Dwm(h, 38, 1)
            if (comp >= 22000)
                this.Dwm(h, 1029, tipo = 2 || tipo = 4)
            if (comp >= 22000 && (tipo = 2 || tipo = 4))
                entera := true
            else
                this.opaco := !this.falso                   ; Windows sin este material: fondo sólido
        }
        this.entera := entera, this.Margen(h)
        DllCall("SendMessageW", "ptr", h, "uint", 0x86, "ptr", 1, "ptr", -1)     ; activa: si no, Windows pinta el material gris liso
        if (h = App.hwnd)
            Papel.Afinidad(h), App.PonPincel()
    }
    static entera := false
    static Margen(h) {                                      ; el material de Windows va detrás de toda la ventana
        mg := Buffer(16, 0)
        loop 4
            NumPut("int", this.entera ? -1 : A_Index = 3 ? 1 : 0, mg, (A_Index - 1) * 4)
        try DllCall("dwmapi\DwmExtendFrameIntoClientArea", "ptr", h, "ptr", mg)
    }
}

; ══════════════════════════ FONDO BORROSO PROPIO ══════════════════════
class Papel {
    static bmp := 0, clave := "", mon := [0, 0, 1, 1]
    static Ruta() {
        a := A_AppData "\Microsoft\Windows\Themes\TranscodedWallpaper"
        if FileExist(a)
            return a
        b := Buffer(1040, 0), DllCall("SystemParametersInfoW", "uint", 0x73, "uint", 520, "ptr", b, "uint", 0)
        return StrGet(b)
    }
    static Prepara(h) {                                     ; una copia chica y borrosa del fondo, del tamaño del monitor / 4
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        x := NumGet(mi, 4, "int"), y := NumGet(mi, 8, "int"), w := NumGet(mi, 12, "int") - x, al := NumGet(mi, 16, "int") - y
        k := x "|" y "|" w "|" al "|" Tema.material
        if (k = this.clave)
            return
        if this.bmp
            DllCall("gdiplus\GdipDisposeImage", "ptr", this.bmp)
        this.clave := k, this.mon := [x, y, w, al], im := 0, f := Tema.material = "HyperGlass" ? 14 : Tema.material = "Acrílico" ? 28 : 60
        sw := Max(4, w // f), sh := Max(4, al // f)
        ch := this.Nuevo(sw, sh, &g)
        c := DllCall("GetSysColor", "int", 1, "uint")
        DllCall("gdiplus\GdipGraphicsClear", "ptr", g, "uint", 0xFF000000 | (c & 255) << 16 | c & 0xFF00 | c >> 16 & 255)
        if ((r := this.Ruta()) != "" && FileExist(r) && !DllCall("gdiplus\GdipCreateBitmapFromFile", "wstr", r, "ptr*", &im) && im) {
            DllCall("gdiplus\GdipGetImageWidth", "ptr", im, "uint*", &iw := 0), DllCall("gdiplus\GdipGetImageHeight", "ptr", im, "uint*", &ih := 0)
            e := Max(sw / iw, sh / ih)                      ; ajuste «Rellenar»
            this.Copia(g, im, (sw - iw * e) / 2, (sh - ih * e) / 2, iw * e, ih * e, 0, 0, iw, ih)
            DllCall("gdiplus\GdipDisposeImage", "ptr", im)
        }
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g)
        this.bmp := this.Nuevo(w // 4, al // 4, &g), this.Copia(g, ch, 0, 0, w // 4, al // 4, 0, 0, sw, sh)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", ch)
    }
    static Nuevo(w, h, &g) {
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", 0, "int", 0xE200B, "ptr", 0, "ptr*", &b := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", b, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        return b
    }
    static Copia(g, im, x, y, w, h, sx, sy, sw, sh) {
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &a := 0), DllCall("gdiplus\GdipSetImageAttributesWrapMode", "ptr", a, "int", 3, "uint", 0, "int", 0)
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", im, "float", x, "float", y, "float", w, "float", h
            , "float", sx, "float", sy, "float", sw, "float", sh, "int", 2, "ptr", a, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", a)
    }
    static hdc := 0, hbm := 0, jdc := 0, jbm := 0, jw := 0, jh := 0, lista := ""
    static Monitor(h) {
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        return NumGet(mi, 4, "int") "|" NumGet(mi, 8, "int") "|" NumGet(mi, 12, "int") "|" NumGet(mi, 16, "int")
    }
    static Completa() {                                     ; el fondo borroso y teñido, a tamaño real
        if this.Vivo() {                                    ; HyperGlass en vivo: lo de atrás se copia de la pantalla
            this.mon := StrSplit(this.Monitor(App.hwnd), "|"), this.mon[3] -= this.mon[1], this.mon[4] -= this.mon[2]
            if this.hdc
                DllCall("DeleteDC", "ptr", this.hdc), DllCall("DeleteObject", "ptr", this.hbm)
            this.hdc := Gfx.Seccion(this.mon[3], this.mon[4], &hb, &bits), this.hbm := hb, this.hbits := bits
            ; hasta que llegue la primera copia: el tono del tema, no negro
            DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", this.mon[3], "int", this.mon[4], "int", this.mon[3] * 4, "int", 0xE200B, "ptr", bits, "ptr*", &im := 0)
            DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", im, "ptr*", &g := 0)
            DllCall("gdiplus\GdipGraphicsClear", "ptr", g, "uint", Tema.P.oscuro ? 0xFF1C1C1C : 0xFFF3F3F3)
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", im)
            this.clave := "vivo", this.reg := "", this.kPrev := ""
            return
        }
        this.Prepara(App.hwnd), w := this.mon[3], h := this.mon[4]
        if this.hdc
            DllCall("DeleteDC", "ptr", this.hdc), DllCall("DeleteObject", "ptr", this.hbm)
        this.hdc := Gfx.Seccion(w, h, &hb, &bits), this.hbm := hb, this.hbits := bits
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", w * 4, "int", 0xE200B, "ptr", bits, "ptr*", &im := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", im, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 3), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        this.Copia(g, this.bmp, 0, 0, w, h, 0, 0, w // 4, h // 4)
        d := Tema.P.oscuro, m := Tema.material
        q := m = "Mica" ? [0x202020, 0.62, 0xF3F3F3, 0.66] : m = "Mica Alt" ? [0x101010, 0.42, 0xDADADA, 0.55] : m = "Acrílico" ? [0x2C2C2C, 0.28, 0xFCFCFC, 0.36] : [0x101010, 0.05, 0xFFFFFF, 0.08]
        DllCall("gdiplus\GdipFillRectangle", "ptr", g, "ptr", Gfx.Pincel(Tema.Col(q[d ? 1 : 3], q[d ? 2 : 4])), "float", 0, "float", 0, "float", w, "float", h)
        DllCall("gdiplus\GdipFlush", "ptr", g, "int", 1), DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", im)
    }
    ; px, py: posición en pantalla para la que se arma (si no, la actual)
    static Junta(x, y, w, h, px := "", py := "") {          ; fondo + interfaz de una zona. Devuelve el DC listo para mostrar
        Critical
        if (this.ocupado || this.juntando) && this.jdc      ; se metió en el medio de otra: usa lo que ya está armado
            return this.jdc
        this.juntando := true
        try
            return this.Junta2(x, y, w, h, px, py)
        finally
            this.juntando := false
    }
    static juntando := false
    static Junta2(x, y, w, h, px, py) {
        k := this.Llave(App.hwnd)
        if (k != this.lista || this.clave = "")
            this.Completa(), this.lista := k
        if (this.jw != Gfx.w || this.jh != Gfx.h) {
            if this.jdc
                DllCall("DeleteDC", "ptr", this.jdc), DllCall("DeleteObject", "ptr", this.jbm)
            this.jdc := Gfx.Seccion(Gfx.w, Gfx.h, &hb, &bits), this.jbm := hb, this.jw := Gfx.w, this.jh := Gfx.h
        }
        if (px = "")
            b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", App.hwnd, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (this.Vivo() && !this.moviendo && this.reg != px "|" py "|" Gfx.w "|" Gfx.h "|" this.Ajustes())
            this.Captura(px, py)
        sx := px - this.mon[1] + x, sy := py - this.mon[2] + y
        if (sx < 0 || sy < 0 || sx + w > this.mon[3] || sy + h > this.mon[4])
            DllCall("PatBlt", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "uint", 0x42)
        DllCall("BitBlt", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "ptr", this.hdc, "int", sx, "int", sy, "uint", 0xCC0020)
        DllCall("gdi32\GdiAlphaBlend", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "ptr", Gfx.hdc, "int", x, "int", y, "int", w, "int", h, "uint", 0x01FF0000)
        return this.jdc
    }
    ; ── HyperGlass en vivo: copia lo que hay detrás de la ventana (íconos y otras ventanas) ──
    ; La ventana se excluye de las capturas de pantalla, así la copia muestra lo que tapa.
    static hbits := 0, reg := "", kPrev := "", fVive := 0, fuente := 0
    static cdc := 0, cbm := 0, cw := 0, ch := 0, sdc := 0, sbm := 0, sbits := 0, sAw := 0, sAh := 0, tdc := 0, tbm := 0, prev := Buffer(0), ocupado := false
    static vivoOk := Integer(StrSplit(A_OSVersion, ".")[3]) >= 19041          ; Windows 10 2004 o posterior
    static Llave(h) => this.Monitor(h) "|" Tema.material "|" Tema.P.oscuro "|" (this.Vivo() ? 1 : 0)      ; si cambia, hay que rehacer el fondo
    static Vivo() => this.vivoOk && Tema.vivo && Tema.falso && Tema.material = "HyperGlass"
    ; Para copiar lo de atrás, la ventana se saca de las capturas (afinidad). Solo se hace mientras
    ; el vidrio se está actualizando: si la ventana no está al frente, o justo antes de una captura
    ; de pantalla (Win+Mayús+S o Impr Pant), se vuelve a mostrar con la última imagen del vidrio.
    static afin := false, afinT := 0, pausa := 0, conTeclas := false      ; ojo: «teclas» chocaría con el método Teclas
    static PonAfin(h, on) {
        if (on = this.afin)
            return true
        if this.fuente                                      ; pruebas: no hace falta sacarla de las capturas
            return (this.afin := on, true)
        if !DllCall("SetWindowDisplayAffinity", "ptr", h, "uint", on ? 0x11 : 0) {
            if on
                this.vivoOk := false                        ; este Windows no lo deja: queda el fondo de pantalla
            return false
        }
        this.afin := on, this.afinT := A_TickCount + 150    ; Windows tarda un par de cuadros en aplicarlo
        return true
    }
    static moviendo := false, conMover := false
    static MMover(w, l, m, h) {                             ; 0x231 empieza a arrastrar · 0x232 lo suelta
        if (h != App.hwnd || !this.Vivo())
            return
        Critical
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (m = 0x231) {
            this.moviendo := false
            ; (se probó copiar en cada movimiento: con el procesador no llega a tiempo, quedan copias fantasma y se traba)
            if this.Captura(px, py, true)                   ; todo el monitor de una vez; si no se pudo, sigue copiando en cada movimiento
                this.moviendo := true, this.kPrev := ""
        } else if this.moviendo {
            this.moviendo := false, this.reg := "", this.kPrev := ""
            this.Junta(0, 0, Gfx.w, Gfx.h, px, py)          ; vuelve a copiar solo lo de atrás, con la refracción
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", this.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        }
    }
    static PuedeCopiar() => this.fuente || this.afin && A_TickCount >= this.afinT
    static Afinidad(h) {
        on := this.Vivo()
        if (on && !this.PonAfin(h, true))
            on := false
        if (!on && !this.fuente)                            ; sin vidrio propio: siempre vuelve a salir en las capturas
            DllCall("SetWindowDisplayAffinity", "ptr", h, "uint", 0), this.afin := false
        if !this.fVive
            this.fVive := ObjBindMethod(this, "Vive")
        SetTimer(this.fVive, on ? 120 : 0), this.clave := "", this.reg := "", this.Teclas(on)
        if (on && !this.conMover)
            OnMessage(0x231, ObjBindMethod(this, "MMover")), OnMessage(0x232, ObjBindMethod(this, "MMover")), this.conMover := true
    }
    static Teclas(on) {                                     ; atajos de captura de pantalla de Windows
        if (on = this.conTeclas)
            return
        for t in ["$#+s", "$PrintScreen", "$#PrintScreen", "$!PrintScreen"]
            try Hotkey(t, ObjBindMethod(this, "Foto", SubStr(t, 2)), on ? "On" : "Off")
        this.conTeclas := on
    }
    static Foto(tecla, *) {                                 ; antes de la captura, la ventana vuelve a aparecer
        this.pausa := A_TickCount + 3000
        if this.afin {
            this.PonAfin(App.hwnd, false)
            loop 2
                try DllCall("dwmapi\DwmFlush")
        }
        SendInput(tecla = "#+s" ? "{Blind}s" : "{Blind}{PrintScreen}")
    }
    static Ajustes() => Tema.escarcha "|" Tema.tinte "|" Tema.refraccion "|" Tema.saturacion "|" Tema.capa "|" Tema.P.oscuro "|" Tema.tono "|" (Tema.refMax && DllCall("IsZoomed", "ptr", App.hwnd))
    static Vive() {                                         ; cada 120 ms: si cambió lo de atrás, lo vuelve a mostrar
        Critical                                            ; sin esto, un dibujo podía meterse en el medio y cambiar las superficies que se están usando
        h := App.hwnd
        if (!this.Vivo() || !Gfx.g || !DllCall("IsWindowVisible", "ptr", h) || DllCall("IsIconic", "ptr", h))
            return
        if (A_TickCount < this.pausa)                      ; se está sacando una captura de pantalla
            return
        if (Tema.congela && DllCall("GetForegroundWindow", "ptr") != h)
            return this.PonAfin(h, false)                   ; congelado: no copia nada, así que puede salir en las capturas
        if !this.afin
            return this.PonAfin(h, true)                    ; volvió al frente: la saca de las capturas y espera a que se aplique
        if (App.pintando || App.sucio != "" || GetKeyState("LButton", "P") && App.HasOwnProp("arrastre") && App.arrastre)
            return
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (this.Llave(h) != this.lista || this.clave = "")
            return App.Refresca()
        if !this.Captura(px, py)
            return
        this.Junta(0, 0, Gfx.w, Gfx.h, px, py)
        dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
        DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", this.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", h, "ptr", dc)
    }
    static Suelta(dc, bm) {
        if dc
            DllCall("DeleteDC", "ptr", dc), DllCall("DeleteObject", "ptr", bm)
    }
    ; Copia la zona de la ventana (con margen), la desenfoca, la tiñe y la deja en el fondo.
    ; Devuelve false si lo de atrás no cambió desde la última vez.
    static Captura(px, py, todo := false) {
        Critical
        if this.ocupado                                     ; nunca dos a la vez: la segunda usaría superficies que la primera está cambiando
            return false
        this.ocupado := true
        try
            return this.Captura2(px, py, todo)
        finally
            this.ocupado := false
    }
    ; todo: copia el monitor entero (al empezar a arrastrar), para mover la ventana sin volver a copiar
    static Captura2(px, py, todo := false) {
        if !this.PuedeCopiar()                              ; la ventana todavía sale en la pantalla copiada: se copiaría a sí misma
            return false
        mx := this.mon[1], my := this.mon[2], ww := Gfx.w, wh := Gfx.h, m := 64
        x0 := Max(mx, px - m), y0 := Max(my, py - m), x1 := Min(mx + this.mon[3], px + ww + m), y1 := Min(my + this.mon[4], py + wh + m)
        if todo
            x0 := mx, y0 := my, x1 := mx + this.mon[3], y1 := my + this.mon[4]
        rw := x1 - x0, rh := y1 - y0
        if (rw <= 0 || rh <= 0)
            return false
        if (rw > this.cw || rh > this.ch)
            this.Suelta(this.cdc, this.cbm), this.cw := Max(rw, this.cw), this.ch := Max(rh, this.ch), this.cdc := Gfx.Seccion(this.cw, this.ch, &hb, &bits), this.cbm := hb
        pan := this.fuente || DllCall("GetDC", "ptr", 0, "ptr")              ; fuente: solo para las pruebas
        DllCall("BitBlt", "ptr", this.cdc, "int", 0, "int", 0, "int", rw, "int", rh, "ptr", pan, "int", x0, "int", y0, "uint", 0x40CC0020)
        if !this.fuente
            DllCall("ReleaseDC", "ptr", 0, "ptr", pan)
        ; se trabaja a la mitad del tamaño: alcanza para el desenfoque y es cuatro veces más rápido
        sw := Max(2, Ceil(rw / 2)), sh := Max(2, Ceil(rh / 2))
        if (sw > this.sAw || sh > this.sAh) {                ; solo cambia si la zona crece, nunca al mover la escarcha
            aw := Max(sw, Ceil(this.cw / 2) + 2), ah := Max(sh, Ceil(this.ch / 2) + 2)
            this.Suelta(this.sdc, this.sbm), this.Suelta(this.tdc, this.tbm), this.sdc := this.tdc := 0
            this.sdc := Gfx.Seccion(aw, ah, &hb, &bits), this.sbm := hb, this.sbits := bits
            this.tdc := Gfx.Seccion(aw, ah, &hb2, &bits2), this.tbm := hb2
            if (!bits || !bits2) {
                this.Suelta(this.sdc, this.sbm), this.Suelta(this.tdc, this.tbm), this.sdc := this.tdc := this.sAw := this.sAh := 0
                return false
            }
            this.sAw := aw, this.sAh := ah, this.prev := Buffer(aw * ah * 4, 0)
        }
        DllCall("SetStretchBltMode", "ptr", this.sdc, "int", 4), DllCall("SetBrushOrgEx", "ptr", this.sdc, "int", 0, "int", 0, "ptr", 0)
        DllCall("StretchBlt", "ptr", this.sdc, "int", 0, "int", 0, "int", sw, "int", sh, "ptr", this.cdc, "int", 0, "int", 0, "int", rw, "int", rh, "uint", 0xCC0020)
        DllCall("GdiFlush")
        aj := this.Ajustes(), k := x0 "|" y0 "|" rw "|" rh "|" px "|" py "|" ww "|" wh "|" aj, n := this.sAw * 4 * sh
        if (!todo && k == this.kPrev && DllCall("ntdll\RtlCompareMemory", "ptr", this.sbits, "ptr", this.prev, "uptr", n, "uptr") = n)
            return (this.reg := px "|" py "|" ww "|" wh "|" aj, false)
        DllCall("RtlMoveMemory", "ptr", this.prev, "ptr", this.sbits, "uptr", n), this.kPrev := k
        this.Desenfoca(sw, sh, Round(Tema.escarcha / 100 * 24))
        ; agranda lo chico sobre el fondo, con saturación y tinte
        mw := this.mon[3], mh := this.mon[4]
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", mw, "int", mh, "int", mw * 4, "int", 0xE200B, "ptr", this.hbits, "ptr*", &dst := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", dst, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 1)
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", sw, "int", sh, "int", this.sAw * 4, "int", 0x22009, "ptr", this.sbits, "ptr*", &src := 0)
        at := this.Matriz()
        dx := x0 - mx, dy := y0 - my
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", src, "float", dx, "float", dy, "float", rw, "float", rh
            , "float", 0, "float", 0, "float", sw, "float", sh, "int", 2, "ptr", at, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 0)
        d := Tema.P.oscuro, sx := rw / sw, sy := rh / sh     ; píxeles de pantalla por píxel chico
        ; refracción: en los bordes se ve lo que hay un poco más afuera, como a través de un vidrio grueso
        if (!todo && Tema.refraccion > 0 && !(Tema.refMax && DllCall("IsZoomed", "ptr", App.hwnd))) {
            b := Round((5 + Tema.refraccion / 100 * 17) * Gfx.esc), e := 1 + Tema.refraccion / 100 * 2.5, wx := px - x0, wy := py - y0
            DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 1)
            for q in [[wx, wy, b, wh, wx - b * (e - 1), wy, b * e, wh], [wx + ww - b, wy, b, wh, wx + ww - b, wy, b * e, wh]
                , [wx, wy, ww, b, wx, wy - b * (e - 1), ww, b * e], [wx, wy + wh - b, ww, b, wx, wy + wh - b, ww, b * e]]
                DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", src, "float", q[1] + dx, "float", q[2] + dy, "float", q[3], "float", q[4]
                    , "float", q[5] / sx, "float", q[6] / sy, "float", q[7] / sx, "float", q[8] / sy, "int", 2, "ptr", at, "ptr", 0, "ptr", 0)
            DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 0)
            a := Round(Tema.refraccion / 100 * (d ? 70 : 110)) << 24 | 0xFFFFFF
            for q in [[wx, wy, b, wh, 0, a, 0], [wx + ww - b, wy, b, wh, 0, 0, a], [wx, wy, ww, b, 1, a, 0], [wx, wy + wh - b, ww, b, 1, 0, a]] {
                DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", Gfx.RectF(q[1] + dx - 1, q[2] + dy - 1, q[3] + 2, q[4] + 2), "uint", q[6], "uint", q[7], "int", q[5], "int", 0, "ptr*", &br := 0)
                DllCall("gdiplus\GdipFillRectangle", "ptr", g, "ptr", br, "float", q[1] + dx, "float", q[2] + dy, "float", q[3], "float", q[4])
                DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
            }
        }
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", at), DllCall("gdiplus\GdipDisposeImage", "ptr", src)
        DllCall("gdiplus\GdipFlush", "ptr", g, "int", 1), DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", dst)
        DllCall("GdiFlush")
        this.reg := px "|" py "|" ww "|" wh "|" aj
        return true
    }
    ; Desenfoque parejo con GDI puro (anda igual en cualquier equipo): cada pasada promedia
    ; la imagen con una copia corrida 1, 2, 4, 8… píxeles, para un lado y para el otro.
    ; Juntas dan una campana suave, sin cuadraditos.
    static Desenfoca(w, h, r) {
        a := this.sdc, c := this.tdc, s := 1
        while (s <= r && s < w && s < h) {
            for q in [[0, 0, s, 0], [s, 0, 0, 0], [0, 0, 0, s], [0, s, 0, 0]] {      ; derecha, izquierda, abajo, arriba
                hz := A_Index <= 2
                DllCall("BitBlt", "ptr", c, "int", 0, "int", 0, "int", w, "int", h, "ptr", a, "int", 0, "int", 0, "uint", 0xCC0020)
                DllCall("gdi32\GdiAlphaBlend", "ptr", a, "int", q[1], "int", q[2], "int", w - (hz ? s : 0), "int", h - (hz ? 0 : s)
                    , "ptr", c, "int", q[3], "int", q[4], "int", w - (hz ? s : 0), "int", h - (hz ? 0 : s), "uint", 0x800000)
            }
            s *= 2
        }
        DllCall("GdiFlush")
    }
    ; saturación y tinte en una sola matriz de color: sale = k · (saturado) + (1 − k) · tono
    static Matriz() {
        s := Tema.saturacion / 100 * 2, d := Tema.P.oscuro
        k := 1 - Tema.tinte / 100 * (d ? 0.85 : 0.9)
        tn := d ? (Tema.tono = "Grafito" ? 0x202226 : 0x1C1C1C) : 0xF3F3F3
        T := [(tn >> 16 & 255) / 255, (tn >> 8 & 255) / 255, (tn & 255) / 255], L := [0.2126, 0.7152, 0.0722]
        m := Buffer(100, 0)
        loop 3 {
            i := A_Index
            loop 3
                NumPut("float", k * ((1 - s) * L[i] + (A_Index = i ? s : 0)), m, ((i - 1) * 5 + A_Index - 1) * 4)
        }
        loop 3
            NumPut("float", (1 - k) * T[A_Index], m, (20 + A_Index - 1) * 4)
        NumPut("float", 1, m, 23 * 4)                       ; opaco siempre
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &a := 0)
        DllCall("gdiplus\GdipSetImageAttributesWrapMode", "ptr", a, "int", 3, "uint", 0, "int", 0)
        DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "ptr", a, "int", 0, "int", 1, "ptr", m, "ptr", 0, "int", 0)
        return a
    }

}

; ══════════════════════════ CAMPOS CHICOS ═════════════════════════════
class Ed {
    __New(t := "", calc := false) {
        this.t := t, this.c := StrLen(t), this.a := this.c, this.calc := calc
        this.des := 0, this.ox := 0, this.tam := 15, this.f := "n", this.undo := []
    }
    Pon(t) {
        this.Guarda()
        this.t := t, this.c := this.a := StrLen(t)
    }
    Guarda() {
        if (!this.undo.Length || this.undo[-1] !== this.t)
            this.undo.Push(this.t)
        if (this.undo.Length > 60)
            this.undo.RemoveAt(1)
    }
    Deshace() {
        while this.undo.Length {
            t := this.undo.Pop()
            if (t !== this.t) {
                this.t := t, this.c := this.a := StrLen(t)
                return
            }
        }
    }
    Sel => SubStr(this.t, Min(this.a, this.c) + 1, Abs(this.a - this.c))
    Izq => SubStr(this.t, 1, this.c)
    Quita() {
        if (this.a = this.c)
            return false
        i := Min(this.a, this.c), f := Max(this.a, this.c)
        this.t := SubStr(this.t, 1, i) SubStr(this.t, f + 1), this.c := this.a := i
        return true
    }
    Mete(s) {
        this.Guarda(), this.Quita()
        this.t := SubStr(this.t, 1, this.c) s SubStr(this.t, this.c + 1)
        this.c += StrLen(s), this.a := this.c
    }
    Pieza() => this.c > 1 && (NumGet(StrPtr(this.t), (this.c - 2) * 2, "ushort") & 0xFC00) = 0xD800 ? 2 : this.c > 0 ? 1 : 0
    Atras() {
        this.Guarda()
        if !this.Quita() {
            n := this.Pieza()
            this.t := SubStr(this.t, 1, this.c - n) SubStr(this.t, this.c + 1), this.c -= n, this.a := this.c
        }
    }
    Supr() {
        this.Guarda()
        if !this.Quita()
            this.t := SubStr(this.t, 1, this.c) SubStr(this.t, this.c + 2)
    }
    Mueve(p, may) {
        p := Max(0, Min(StrLen(this.t), p)), d := p > this.c ? 1 : -1       ; sin quedar en medio de un emoji
        this.c := p && p < StrLen(this.t) && (NumGet(StrPtr(this.t), p * 2, "ushort") & 0xFC00) = 0xDC00 ? p + d : p
        if !may
            this.a := this.c
    }
    PosDe(x) {                                              ; índice del texto bajo el mouse
        x -= this.ox, prev := 0
        loop StrLen(this.t) {
            w := Gfx.MideC(SubStr(this.t, 1, A_Index), this.tam, this.f)
            if (x < (prev + w) / 2)
                return A_Index - 1
            prev := w
        }
        return StrLen(this.t)
    }
    Dibuja(x, y, w, h, tam, f, col, der, foco) {
        P := Tema.P
        this.tam := tam, this.f := f
        tot := Gfx.MideC(this.t, tam, f), xc := Gfx.MideC(this.Izq, tam, f)
        if (tot <= w - 2)
            ox := der ? x + w - tot - 2 : x
        else {
            this.des := Max(xc - w + 4, Min(this.des, xc))
            this.des := Max(0, Min(this.des, tot - w + 4)), ox := x - this.des
        }
        this.ox := ox
        App.Clip(x - 1, y, w + 2, h)
        if (foco && this.a != this.c) {
            xa := Gfx.MideC(SubStr(this.t, 1, this.a), tam, f)
            Gfx.Caja(ox + Min(xa, xc), y + h / 2 - tam * 0.7, Abs(xa - xc), tam * 1.4, 3, P.acSel)
        }
        Gfx.TextoC(this.t, ox, y, tot + 20, h, tam, col, 0, f)
        if (foco && App.parpadeo && this.a = this.c)
            Gfx.Linea(ox + xc + 0.5, y + h / 2 - tam * 0.62, ox + xc + 0.5, y + h / 2 + tam * 0.62, P.acento, 1.5)
        App.ClipFin()
    }
}

; ══════════════════════════ ARCHIVOS WAV ══════════════════════════════
; escribe un WAV y mantiene al día los datos del principio, así el archivo sirve aunque se corte la luz
class WavEsc {
    __New(ruta, ch, sr) {
        this.ruta := ruta, this.ch := ch, this.sr := sr, this.ba := ch * 2, this.n := 0, this.vez := 0
        this.h := DllCall("CreateFileW", "wstr", ruta, "uint", 0x40000000, "uint", 1, "ptr", 0, "uint", 2, "uint", 0x80, "ptr", 0, "ptr")
        if (this.h = -1)
            this.h := 0, App.Falla("No se pudo escribir en " ruta)
        c := Buffer(44, 0), StrPut("RIFF", c, "CP0"), StrPut("WAVEfmt ", c.Ptr + 8, 8, "CP0")
        NumPut("uint", 16, "ushort", 1, "ushort", ch, "uint", sr, "uint", sr * ch * 2, "ushort", ch * 2, "ushort", 16, c, 16), StrPut("data", c.Ptr + 36, 4, "CP0")
        NumPut("uint", 36, c, 4), this.Crudo(c, 44)
    }
    Crudo(p, n) {
        if (!DllCall("WriteFile", "ptr", this.h, "ptr", p, "uint", n, "uint*", &e := 0, "ptr", 0) || e != n)
            App.Falla("No se pudo escribir en el disco")
    }
    Mete(p, bytes) {
        if (this.n * this.ba + bytes > 4294000000)
            App.Falla("El archivo llegó al tamaño máximo")
        this.Crudo(p, bytes), this.n += bytes // this.ba
        if (A_TickCount - this.vez > 1000)
            this.Cabeza()
    }
    Cabeza() {
        this.vez := A_TickCount, b := Buffer(4), n := this.n * this.ba
        for q in [[4, n + 36], [40, n]]
            DllCall("SetFilePointerEx", "ptr", this.h, "int64", q[1], "ptr", 0, "uint", 0), NumPut("uint", q[2], b), DllCall("WriteFile", "ptr", this.h, "ptr", b, "uint", 4, "uint*", 0, "ptr", 0)
        DllCall("SetFilePointerEx", "ptr", this.h, "int64", 0, "ptr", 0, "uint", 2)
    }
    Cierra() {
        if this.h
            this.Cabeza(), DllCall("CloseHandle", "ptr", this.h), this.h := 0
    }
    __Delete() => this.Cierra()
}
; lee un WAV directo del disco, sin cargarlo en memoria
class Wav {
    h := 0, m := 0, vis := 0
    __New(ruta) {
        this.ruta := ruta
        this.h := DllCall("CreateFileW", "wstr", ruta, "uint", 0x80000000, "uint", 7, "ptr", 0, "uint", 3, "uint", 0x80, "ptr", 0, "ptr")
        if (this.h = -1)
            this.h := 0, App.Falla("No se pudo abrir el archivo")
        DllCall("GetFileSizeEx", "ptr", this.h, "int64*", &t := 0)
        if (t >= 44)
            this.m := DllCall("CreateFileMappingW", "ptr", this.h, "ptr", 0, "uint", 2, "uint", 0, "uint", 0, "ptr", 0, "ptr")
        if this.m
            this.vis := DllCall("MapViewOfFile", "ptr", this.m, "uint", 4, "uint", 0, "uint", 0, "uptr", 0, "ptr")
        if (!this.vis || StrGet(this.vis, 4, "CP0") != "RIFF" || StrGet(this.vis + 8, 4, "CP0") != "WAVE")
            App.Falla("No es un WAV válido")
        o := 12, this.sr := 0, this.p := 0
        while (o + 8 <= t) {
            id := StrGet(this.vis + o, 4, "CP0"), l := NumGet(this.vis, o + 4, "uint")
            if (id = "fmt " && o + 24 <= t) {
                f := NumGet(this.vis, o + 8, "ushort"), this.ch := NumGet(this.vis, o + 10, "ushort"), this.sr := NumGet(this.vis, o + 12, "uint"), bi := NumGet(this.vis, o + 22, "ushort")
                if (f = 0xFFFE && l >= 40)
                    f := NumGet(this.vis, o + 32, "ushort")
                if (f != 1 || bi != 16 || this.ch < 1 || this.ch > 2 || this.sr < 4000 || this.sr > 192000)
                    App.Falla("formato")                    ; lo convierte Windows
            } else if (id = "data" && this.sr) {
                this.p := this.vis + o + 8, this.ba := this.ch * 2, this.n := Min(l, t - o - 8) // this.ba
                break
            }
            o += 8 + l + (l & 1)
        }
        if !this.p
            App.Falla("No es un WAV válido")
    }
    Dur => this.n / this.sr
    Pico(a, b) {                                            ; 0 a 1: lo más fuerte entre dos cuadros, mirando algunas muestras
        a := Max(0, Integer(a)), b := Min(this.n, Integer(b)), d := b - a, mx := 0, p := this.p, ba := this.ba, m := this.ch - 1
        if (d <= 0)
            return 0
        k := Min(d, 40), s := d / k
        loop k
            v := NumGet(p + (a + Integer((A_Index - 1) * s)) * ba + (A_Index & m) * 2, "short"), v := v < 0 ? -v : v, mx := v > mx ? v : mx
        return mx / 32768
    }
    Cierra() {
        if this.vis
            DllCall("UnmapViewOfFile", "ptr", this.vis), this.vis := 0
        if this.m
            DllCall("CloseHandle", "ptr", this.m), this.m := 0
        if this.h
            DllCall("CloseHandle", "ptr", this.h), this.h := 0
    }
    __Delete() => this.Cierra()
}

; ══════════════════════════ FORMATOS (MEDIA FOUNDATION) ═══════════════
class MF {
    static est := 0, gs := Map()
    static AUD := "{73647561-0000-0010-8000-00AA00389B71}", PCM := "{00000001-0000-0010-8000-00AA00389B71}"
    static MAY := "{48EBA18E-F8C9-4687-BF11-0A74C9F96A8F}", SUBT := "{F7E34C9A-42E8-4714-B74B-CB29D72C35E5}", CANAL := "{37E48BF5-645E-4C5B-89DE-ADA9E29B696A}", FREC := "{5FAEEAE7-0290-4C31-9E8A-C534F68D9DBA}"
    static BPS := "{1AAB75C8-CFEF-451C-AB95-AC034B8E1731}", BLOQ := "{322DE230-9EEB-43BD-AB7A-FF412251541D}", BITS := "{F2DEB57F-40FA-4764-AA33-ED4F2D1FF669}", INDEP := "{C9173739-5E56-461C-B713-46FB995CB95F}", DURA := "{6C990D33-BB8E-477A-8598-0D5D96FCD88A}"
    static tipos := Map("m4a", "{00001610-0000-0010-8000-00AA00389B71}", "mp3", "{00000055-0000-0010-8000-00AA00389B71}", "wma", "{00000161-0000-0010-8000-00AA00389B71}", "flac", "{0000F1AC-0000-0010-8000-00AA00389B71}")
    static G(s) {
        if !this.gs.Has(s)
            b := Buffer(16), DllCall("ole32\CLSIDFromString", "wstr", s, "ptr", b, "hresult"), this.gs[s] := b
        return this.gs[s]
    }
    static Ini() {
        if !this.est {
            this.est := -1
            try {
                for d in ["mfplat", "mfreadwrite", "mf"]
                    if !DllCall("LoadLibraryW", "wstr", d ".dll", "ptr")
                        App.Falla(d)
                DllCall("mfplat\MFStartup", "uint", 0x20070, "uint", 1, "hresult"), this.est := 1
            }
        }
        if (this.est < 0)
            App.Falla("A tu Windows le faltan los componentes multimedia")
    }
    static O(p) => ComValue(13, p)
    static Pon(t, k, v) => ComCall(21, t, "ptr", this.G(k), "uint", v)
    static PonG(t, k, v) => ComCall(24, t, "ptr", this.G(k), "ptr", this.G(v))
    static Lee(t, k) => ComCall(7, t, "ptr", this.G(k), "uint*", &v := 0, "int") >= 0 ? v : 0
    static Tipo(sub, ch := 0, sr := 0, bits := 16) {
        DllCall("mfplat\MFCreateMediaType", "ptr*", &p := 0, "hresult"), t := this.O(p)
        this.PonG(t, this.MAY, this.AUD), this.PonG(t, this.SUBT, sub)
        if bits
            this.Pon(t, this.BITS, bits)
        if ch {
            this.Pon(t, this.CANAL, ch), this.Pon(t, this.FREC, sr)
            if (sub = this.PCM)
                this.Pon(t, this.BLOQ, ch * bits // 8), this.Pon(t, this.BPS, sr * ch * bits // 8), this.Pon(t, this.INDEP, 1)
        }
        return t
    }
    static Fuente(ruta) {
        this.Ini(), DllCall("mfreadwrite\MFCreateSourceReaderFromURL", "wstr", ruta, "ptr", 0, "ptr*", &p := 0, "hresult")
        return this.O(p)
    }
    static Dur(ruta) {                                      ; segundos, o -1 si no se puede saber
        try {
            r := this.Fuente(ruta), v := Buffer(24, 0)
            ComCall(12, r, "uint", 0xFFFFFFFF, "ptr", this.G(this.DURA), "ptr", v)
            return NumGet(v, 8, "int64") / 10000000
        }
        return -1
    }
    ; tipo de salida más parecido a la calidad pedida, entre los que ofrece Windows
    static Salida(fmt, ch, sr, kb) {
        mej := 0, dif := 1e18
        try {
            DllCall("mf\MFTranscodeGetAudioOutputAvailableTypes", "ptr", this.G(this.tipos[fmt]), "uint", 0x3F, "ptr", 0, "ptr*", &c := 0, "hresult"), c := this.O(c)
            ComCall(3, c, "uint*", &n := 0)
            loop n {
                ComCall(4, c, "uint", A_Index - 1, "ptr*", &e := 0), e := this.O(e), t := ComObjQuery(e, "{44AE0FA8-EA31-4109-8D2E-4CAE4997C555}")
                if (this.Lee(t, this.CANAL) = ch && this.Lee(t, this.FREC) = sr && (d := Abs(this.Lee(t, this.BPS) * 8 - kb * 1000)) < dif)
                    mej := t, dif := d
            }
        }
        if (!mej && fmt = "flac")
            return this.Tipo(this.tipos[fmt], ch, sr, 16)
        if !mej
            App.Falla("Windows no tiene un codificador para " StrUpper(fmt))
        return mej
    }
}
; convierte cualquier audio a un WAV de trabajo, de a poco para no trabar la ventana
class Decod {
    __New(ruta, dst) {
        this.r := r := MF.Fuente(ruta), this.dst := dst, this.fin := false, this.prog := 0
        ComCall(4, r, "uint", 0xFFFFFFFE, "int", 0), ComCall(4, r, "uint", 0xFFFFFFFD, "int", 1)
        try ComCall(7, r, "uint", 0xFFFFFFFD, "ptr", 0, "ptr", MF.Tipo(MF.PCM))
        catch
            ComCall(7, r, "uint", 0xFFFFFFFD, "ptr", 0, "ptr", MF.Tipo(MF.PCM, 0, 0, 0))
        ComCall(6, r, "uint", 0xFFFFFFFD, "ptr*", &t := 0), t := MF.O(t)
        ch := MF.Lee(t, MF.CANAL), sr := MF.Lee(t, MF.FREC), bi := MF.Lee(t, MF.BITS)
        if (ch < 1 || ch > 2 || bi != 16)
            App.Falla("Este audio tiene un formato que no se puede abrir")
        v := Buffer(24, 0), this.tot := 0
        try ComCall(12, r, "uint", 0xFFFFFFFF, "ptr", MF.G(MF.DURA), "ptr", v), this.tot := NumGet(v, 8, "int64") / 10000000
        this.w := WavEsc(dst, ch, sr)
    }
    Paso(ms) {
        t0 := A_TickCount
        loop {
            ComCall(9, this.r, "uint", 0xFFFFFFFD, "uint", 0, "uint*", 0, "uint*", &fl := 0, "int64*", 0, "ptr*", &s := 0)
            if s {
                s := MF.O(s), ComCall(41, s, "ptr*", &b := 0), b := MF.O(b)
                ComCall(3, b, "ptr*", &p := 0, "uint*", 0, "uint*", &n := 0), this.w.Mete(p, n), ComCall(4, b)
            }
            if (fl & 0x23) {                                ; terminó, hubo un error o cambió el formato en el medio
                this.w.Cierra(), this.r := 0, this.fin := true
                return true
            }
            if (A_TickCount - t0 >= ms)
                break
        }
        this.prog := this.tot ? Min(1, this.w.n / this.w.sr / this.tot) : 0
        return false
    }
    Corta() => (this.w.Cierra(), this.r := 0)
}
; guarda uno o más tramos de un WAV en el formato elegido
class Codif {
    __New(src, tramos, dst, fmt, kb) {
        this.src := src, this.tramos := tramos, this.dst := dst, this.fmt := fmt, this.i := 1, this.pos := tramos[1][1], this.hecho := 0, this.tot := 0, this.w := 0, this.e := 0
        for t in tramos
            this.tot += t[2] - t[1]
        if (fmt = "wav") {
            this.e := WavEsc(dst, src.ch, src.sr)
            return
        }
        MF.Ini(), sal := MF.Salida(fmt, src.ch, src.sr, kb)
        try FileDelete(dst)
        DllCall("mfreadwrite\MFCreateSinkWriterFromURL", "wstr", dst, "ptr", 0, "ptr", 0, "ptr*", &p := 0, "hresult"), this.w := MF.O(p)
        ComCall(3, this.w, "ptr", sal, "uint*", &ix := 0), this.ix := ix
        ComCall(4, this.w, "uint", ix, "ptr", MF.Tipo(MF.PCM, src.ch, src.sr), "ptr", 0), ComCall(5, this.w)
    }
    prog => this.tot ? this.hecho / this.tot : 1
    Paso(ms) {
        t0 := A_TickCount, s := this.src
        while (this.i <= this.tramos.Length) {
            t := this.tramos[this.i], n := Min(s.sr // 2, t[2] - this.pos)
            if (n <= 0) {
                if (++this.i <= this.tramos.Length)
                    this.pos := this.tramos[this.i][1]
                continue
            }
            p := s.p + this.pos * s.ba, l := n * s.ba
            if this.e
                this.e.Mete(p, l)
            else {
                DllCall("mfplat\MFCreateMemoryBuffer", "uint", l, "ptr*", &b := 0, "hresult"), b := MF.O(b)
                ComCall(3, b, "ptr*", &q := 0, "ptr", 0, "ptr", 0), DllCall("RtlMoveMemory", "ptr", q, "ptr", p, "uptr", l), ComCall(4, b), ComCall(6, b, "uint", l)
                DllCall("mfplat\MFCreateSample", "ptr*", &m := 0, "hresult"), m := MF.O(m), ComCall(42, m, "ptr", b)
                ComCall(36, m, "int64", Round(this.hecho * 10000000 / s.sr)), ComCall(38, m, "int64", Round(n * 10000000 / s.sr)), ComCall(6, this.w, "uint", this.ix, "ptr", m)
            }
            this.pos += n, this.hecho += n
            if (A_TickCount - t0 >= ms)
                return false
        }
        if this.e
            this.e.Cierra()
        else
            ComCall(11, this.w), this.w := 0
        return true
    }
    Corta() {
        if this.e
            this.e.Cierra()
        this.w := 0
    }
}

; ══════════════════════════ GRABACIÓN (WASAPI) ════════════════════════
class Mezcla {                                              ; suma dos sonidos de a 4 muestras por vez, sin que se deformen
    static Suma(a, b, n) {                                  ; a += b, n = bytes
        static B7 := 0x7FFF7FFF7FFF7FFF, B8 := ~0x7FFF7FFF7FFF7FFF
        loop n // 8 {
            o := (A_Index - 1) * 8, y := NumGet(b, o, "int64")
            if !y
                continue
            x := NumGet(a, o, "int64"), s := ((x & B7) + (y & B7)) ^ ((x ^ y) & B8)
            if (~(x ^ y) & (x ^ s) & B8) {                  ; alguna se pasó del máximo: esas van una por una
                loop 4
                    q := o + (A_Index - 1) * 2, NumPut("short", Max(-32768, Min(32767, NumGet(a, q, "short") + NumGet(b, q, "short"))), a, q)
            } else
                NumPut("int64", s, a, o)
        }
        loop Mod(n, 8) // 2
            q := n - A_Index * 2, NumPut("short", Max(-32768, Min(32767, NumGet(a, q, "short") + NumGet(b, q, "short"))), a, q)
    }
}
class Canal {                                               ; una entrada de sonido: un micrófono, o lo que suena en la PC
    __New(id, pc, ch, sr) {
        this.ch := ch, this.sr := sr, this.ba := ch * 2, this.pc := pc
        d := Grab.Disp(id, pc), ComCall(3, d, "ptr", MF.G("{1CB9AD4C-DBFA-4C32-B178-C2F568A703B2}"), "uint", 23, "ptr", 0, "ptr*", &p := 0), this.c := MF.O(p)
        f := Buffer(18, 0), NumPut("ushort", 1, "ushort", ch, "uint", sr, "uint", sr * ch * 2, "ushort", ch * 2, "ushort", 16, f)
        fl := 0x88000000 | (pc && !Grab.simula ? 0x20000 : 0) ; que Windows convierta al formato pedido, y guarde hasta 5 segundos si la PC se traba
        ComCall(3, this.c, "int", 0, "uint", fl, "int64", 50000000, "int64", 0, "ptr", f, "ptr", 0)
        ComCall(14, this.c, "ptr", MF.G("{C8ADBD64-E71E-48A0-A4DE-185C395CD317}"), "ptr*", &p := 0), this.cc := MF.O(p)
        this.b := Buffer(sr * this.ba * 12), this.n := 0     ; lo recibido y todavía no usado
    }
    Va() => ComCall(10, this.c)
    Para() {
        try ComCall(11, this.c), ComCall(12, this.c)
        this.n := 0
    }
    Junta() {                                               ; trae todo lo que haya llegado
        loop {
            ComCall(5, this.cc, "uint*", &k := 0)
            if !k
                break
            ComCall(3, this.cc, "ptr*", &p := 0, "uint*", &k := 0, "uint*", &fl := 0, "ptr", 0, "ptr", 0), l := k * this.ba
            if (this.n + l > this.b.Size)
                l := 0
            if (fl & 2)
                DllCall("RtlZeroMemory", "ptr", this.b.Ptr + this.n, "uptr", l)
            else
                DllCall("RtlMoveMemory", "ptr", this.b.Ptr + this.n, "ptr", p, "uptr", l)
            this.n += l, ComCall(4, this.cc, "uint", k)
        }
    }
    Saca(l) {
        l := Min(l, this.n), this.n -= l
        if this.n
            DllCall("RtlMoveMemory", "ptr", this.b, "ptr", this.b.Ptr + l, "uptr", this.n)
    }
}
class Grab {
    static est := 0, simula := false, mic := 0, pc := 0, w := 0, sr := 48000, picos := [], nivel := 0, prueba := 0     ; est: 0 nada · 1 grabando · 2 en pausa
    static en := 0
    static Enum() => this.en ? this.en : this.en := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
    static Disp(id, pc) {
        e := this.Enum()
        if (id != "" && !pc)
            try {
                ComCall(5, e, "wstr", id, "ptr*", &d := 0), d := MF.O(d), ComCall(6, d, "uint*", &s := 0)
                if (s = 1)
                    return d
            }
        ComCall(4, e, "int", pc && !this.simula ? 0 : 1, "int", 0, "ptr*", &d := 0)
        return MF.O(d)
    }
    static Lista() {                                        ; micrófonos conectados: [[id, nombre], …]
        L := []
        try {
            ComCall(3, this.Enum(), "int", 1, "uint", 1, "ptr*", &c := 0), c := MF.O(c), ComCall(3, c, "uint*", &n := 0)
            loop n
                try {
                    ComCall(4, c, "uint", A_Index - 1, "ptr*", &d := 0), d := MF.O(d), ComCall(5, d, "ptr*", &s := 0), id := StrGet(s), DllCall("ole32\CoTaskMemFree", "ptr", s)
                    ComCall(4, d, "uint", 0, "ptr*", &q := 0), q := MF.O(q), k := Buffer(20), v := Buffer(24, 0)
                    DllCall("RtlMoveMemory", "ptr", k, "ptr", MF.G("{A45C254E-DF1C-4EFD-8020-67D146A850E0}"), "uptr", 16), NumPut("uint", 14, k, 16), ComCall(5, q, "ptr", k, "ptr", v)
                    nom := NumGet(v, 0, "ushort") = 31 ? StrGet(NumGet(v, 8, "ptr")) : "Micrófono", DllCall("ole32\PropVariantClear", "ptr", v), L.Push([id, nom])
                }
        }
        return L
    }
    ; volumen del micrófono en Windows
    static VolObj(id) {
        ComCall(3, this.Disp(id, false), "ptr", MF.G("{5CDF2C82-841E-4546-9722-0CF74078229A}"), "uint", 23, "ptr", 0, "ptr*", &p := 0)
        return MF.O(p)
    }
    static Vol(id) {                                        ; [0 a 1, ¿silenciado?] o 0 si no hay
        try {
            v := this.VolObj(id), ComCall(9, v, "float*", &f := 0), ComCall(15, v, "int*", &m := 0)
            return [f, m != 0]
        }
        return 0
    }
    static PonVol(id, f) {
        try v := this.VolObj(id), ComCall(7, v, "float", Max(0, Min(1, f)), "ptr", 0), ComCall(14, v, "int", 0, "ptr", 0)
    }
    ; modo: 1 micrófono · 2 lo que suena en la PC · 3 los dos
    static Empieza(ruta, modo, id, ch) {
        this.PruebaFin(), this.Suelta(), this.modo := modo, this.id := id, this.ch := ch, this.ba := ch * 2
        try this.Abre(), this.w := WavEsc(ruta, ch, this.sr)
        catch as e {
            this.Suelta(), this.w := 0
            throw e
        }
        this.picos := [], this.pm := 0, this.pn := 0, this.calla := 0, this.nivel := 0, this.Arranca()
        DllCall("SetThreadExecutionState", "uint", 0x80000001) ; que la PC no se duerma mientras graba
    }
    static Abre() {
        if (this.modo != 2)
            this.mic := Canal(this.id, false, this.ch, this.sr)
        if (this.modo != 1)
            this.pc := Canal("", true, this.ch, this.sr)
    }
    static Arranca() {
        for c in [this.mic, this.pc]
            if c
                c.Va()
        this.reloj := this.Ahora(), this.dado := 0, this.est := 1
    }
    static Sigue() {                                        ; al pausar se suelta el micrófono, así que acá se vuelve a pedir
        if (this.est != 2)
            return
        try this.Abre()
        catch as e {
            this.Suelta()
            throw e
        }
        this.Arranca()
    }
    static Pausa() {
        if (this.est != 1)
            return
        this.Toma()
        if (this.est = 1)
            this.Suelta(), this.est := 2, this.nivel := 0
    }
    static ParaTodo() {
        for c in [this.mic, this.pc]
            if c
                c.Para()
    }
    static Suelta() => (this.ParaTodo(), this.mic := 0, this.pc := 0)
    static Termina() {                                      ; devuelve los segundos grabados
        if (this.est = 1)
            try this.Toma()
        this.est := 0, this.Suelta(), n := 0
        if this.w
            try n := this.w.n / this.sr, this.w.Cierra()
        this.w := 0, this.nivel := 0, DllCall("SetThreadExecutionState", "uint", 0x80000000)
        return n
    }
    static Ahora() => (DllCall("QueryPerformanceFrequency", "int64*", &f := 0), DllCall("QueryPerformanceCounter", "int64*", &c := 0), c / f)
    static Seg => this.w ? this.w.n / this.sr : 0
    static saltea := false
    static Toma() {                                         ; se llama varias veces por segundo
        if (this.est != 1)
            return
        for c in [this.mic, this.pc]
            if c
                c.Junta()
        if this.mic {
            m := this.mic, l := m.n
            if (this.pc && l) {
                q := this.pc, k := Min(l, q.n), Mezcla.Suma(m.b.Ptr, q.b.Ptr, k), q.Saca(k)
                if (q.n > this.sr * this.ba // 4)           ; los relojes de cada aparato no van iguales: evita que se separen
                    q.Saca(q.n - this.sr * this.ba // 20)
            }
            if l
                this.Escribe(m.b.Ptr, l), m.Saca(l)
            return
        }
        c := this.pc                                        ; si no suena nada, Windows no manda nada: se completa con silencio
        if (l := c.n)
            this.Escribe(c.b.Ptr, l), c.Saca(l), this.dado += l // this.ba
        fal := Integer((this.Ahora() - this.reloj) * this.sr) - this.dado
        if (fal > this.sr * 0.12) {
            fal -= this.sr // 25, this.dado += fal
            z := Buffer(this.sr * this.ba, 0)
            while (fal > 0)
                k := Min(fal, this.sr), this.Escribe(z.Ptr, k * this.ba), fal -= k
        }
    }
    static Escribe(p, l) {
        ba := this.ba, n := l // ba, i := 0, blo := this.sr // 20, top := 0, sil := this.calla
        while (i < n) {                                     ; un pico cada 50 milésimas, para dibujar la onda
            k := Min(n - i, blo - this.pn), mx := this.pm, j := i
            loop Ceil(k / 8)
                v := NumGet(p + j * ba, "short"), v := v < 0 ? -v : v, mx := v > mx ? v : mx, j += 8
            i += k, this.pn += k, this.pm := mx
            if (this.pn >= blo) {
                q := mx / 32768, this.nivel := Max(q, this.nivel * 0.75), top := Max(top, q)
                if (this.saltea && q < 0.012)
                    this.calla++
                else
                    this.calla := 0
                if (this.calla <= 30)
                    this.picos.Push(q)
                this.pn := 0, this.pm := 0
            }
        }
        if (this.w && (sil <= 30 || this.calla <= 30))
            this.w.Mete(p, l)
    }
    ; medidor de nivel sin grabar
    static PruebaVa(id) {
        this.PruebaFin()
        if !this.est
            this.prueba := Canal(id, false, 1, this.sr), this.prueba.Va()
    }
    static PruebaFin() {
        if this.prueba
            this.prueba.Para(), this.prueba := 0, this.nivel := 0
    }
    static PruebaMide() {
        c := this.prueba, c.Junta(), mx := 0
        loop c.n // 16
            v := NumGet(c.b, (A_Index - 1) * 16, "short"), v := v < 0 ? -v : v, mx := v > mx ? v : mx
        c.n := 0, this.nivel := Max(mx / 32768, this.nivel * 0.8)
    }
}

; ══════════════════════════ REPRODUCCIÓN ══════════════════════════════
class Repro {
    static h := 0, w := 0, va := false, pos := 0, vel := 1.0, vol := 1.0, cola := [], cab := [], nt := 0, desde := 0, hasta := 0, emp := false
    static Pone(w) {
        this.Cierra(), this.w := w, this.pos := 0, this.desde := 0, this.hasta := w ? w.n : 0
    }
    static Abre() {
        w := this.w, f := Buffer(18, 0), NumPut("ushort", 1, "ushort", w.ch, "uint", w.sr, "uint", w.sr * w.ba, "ushort", w.ba, "ushort", 16, f)
        if (r := DllCall("winmm\waveOutOpen", "ptr*", &h := 0, "uint", 0xFFFFFFFF, "ptr", f, "ptr", 0, "ptr", 0, "uint", 0, "uint"))
            App.Falla(r = 2 || r = 6 ? "No hay parlantes ni auriculares conectados" : "Windows no pudo reproducir el sonido (" r ")")
        this.h := h, this.nf := (w.sr // 50) * 2, this.cab := []
        loop 7 {
            b := Buffer(48 + this.nf * w.ba, 0), NumPut("ptr", b.Ptr + 48, "uint", this.nf * w.ba, b), DllCall("winmm\waveOutPrepareHeader", "ptr", h, "ptr", b, "uint", 48), NumPut("uint", NumGet(b, 24, "uint") | 1, b, 24)
            this.cab.Push(b)
        }
        this.PonVol(this.vol)
    }
    static PonVol(v) {
        this.vol := Max(0, Min(1, v)), k := Round(this.vol * 65535)
        if this.h
            DllCall("winmm\waveOutSetVolume", "ptr", this.h, "uint", k << 16 | k)
    }
    static Va1() {
        if (!this.w || this.va)
            return
        if !this.h
            this.Abre()
        if (this.pos >= this.hasta - 1 || this.pos < this.desde)
            this.pos := this.desde
        this.sp := this.pos, this.nat := -1, this.cola := [], this.nt := 0, this.va := true, this.Tic()
    }
    static Pausa() {
        if !this.va
            return
        this.Mide(), this.va := false, this.Vacia()
    }
    static Vacia() {
        if this.h
            DllCall("winmm\waveOutReset", "ptr", this.h)
        this.cola := [], this.nt := 0
    }
    static Ir(f) {
        this.pos := Max(this.desde, Min(this.hasta, Integer(f)))
        if this.va
            this.Vacia(), this.sp := this.pos, this.nat := -1, this.Tic()
    }
    static PonVel(v) {
        if this.va
            this.Mide()
        this.vel := v, this.Ir(this.pos)
    }
    static Mide() {                                         ; en qué parte del archivo está lo que se escucha ahora
        t := Buffer(12, 0), NumPut("uint", 2, t), DllCall("winmm\waveOutGetPosition", "ptr", this.h, "ptr", t, "uint", 12)
        k := NumGet(t, 0, "uint") = 4 ? NumGet(t, 4, "uint") // this.w.ba : NumGet(t, 4, "uint")
        for q in this.cola
            if (k < q[1] + q[2]) {
                this.pos := Min(this.hasta, Integer(q[3] + Max(0, k - q[1]) * this.vel))
                return
            }
    }
    static Tic() {                                          ; repone los pedazos que ya sonaron. Devuelve true si terminó
        if !this.va
            return false
        libre := 0
        for b in this.cab
            if (NumGet(b, 24, "uint") & 1) {
                if (this.sp < this.hasta) {
                    a := this.sp, n := this.Llena(b.Ptr + 48), NumPut("uint", n * this.w.ba, b, 8), NumPut("uint", NumGet(b, 24, "uint") & ~1, b, 24)
                    if DllCall("winmm\waveOutWrite", "ptr", this.h, "ptr", b, "uint", 48)
                        App.Falla("Se perdió la salida de sonido")
                    this.cola.Push([this.nt, n, a]), this.nt += n
                } else
                    libre++
            }
        this.Mide()
        while (this.cola.Length > 16)
            this.cola.RemoveAt(1)
        if (libre = this.cab.Length) {
            this.va := false, this.Vacia(), this.pos := this.desde
            return true
        }
        return false
    }
    ; llena un pedazo de salida. A otra velocidad busca empalmes parecidos, así no cambia el tono de la voz
    static Llena(d) {
        w := this.w, ba := w.ba, nf := this.nf
        if (this.vel = 1) {
            a := Integer(this.sp), n := Min(nf, this.hasta - a), DllCall("RtlMoveMemory", "ptr", d, "ptr", w.p + a * ba, "uptr", n * ba), this.sp := a + n
            return n
        }
        hs := nf // 2, ov := w.sr // 100, bus := w.sr * 12 // 1000, tope := w.n - hs - ov - 1, hizo := 0
        loop 2 {
            if (this.sp >= this.hasta)
                break
            id := Integer(this.sp)
            if (tope < bus || id >= tope) {                 ; el final, muy cortito: tal cual
                a := this.nat >= 0 ? Min(this.nat, w.n) : id, n := Min(hs, w.n - a), DllCall("RtlMoveMemory", "ptr", d, "ptr", w.p + a * ba, "uptr", n * ba), hizo += n, d += n * ba, this.sp := this.hasta
                break
            }
            if (this.nat < 0 || this.nat > tope)
                c := id, DllCall("RtlMoveMemory", "ptr", d, "ptr", w.p + c * ba, "uptr", hs * ba)
            else {
                c := this.Empalma(this.nat, Max(0, id - bus), Min(tope, id + bus), ov), x := w.p + this.nat * ba, y := w.p + c * ba, ch := w.ch
                loop ov {
                    f := A_Index / ov, o := (A_Index - 1) * ba
                    NumPut("short", Round(NumGet(x, o, "short") * (1 - f) + NumGet(y, o, "short") * f), d, o)
                    if (ch = 2)
                        o += 2, NumPut("short", Round(NumGet(x, o, "short") * (1 - f) + NumGet(y, o, "short") * f), d, o)
                }
                DllCall("RtlMoveMemory", "ptr", d + ov * ba, "ptr", y + ov * ba, "uptr", (hs - ov) * ba)
            }
            this.nat := c + hs, this.sp += hs * this.vel, hizo += hs, d += hs * ba
        }
        return hizo
    }
    static Empalma(nat, a, b, ov) {
        p := this.w.p, ba := this.w.ba, s := ov // 24, r := [], mej := a, mv := -1e18
        loop 24
            r.Push(NumGet(p + (nat + (A_Index - 1) * s) * ba, "short"))
        prueba(c) {
            x := p + c * ba, v := 0, e := 1, st := s * ba
            for q in r
                z := NumGet(x, "short"), v += q * z, e += z * z, x += st
            v := v / Sqrt(e)
            if (v > mv)
                mv := v, mej := c
        }
        c := a
        while (c <= b)
            prueba(c), c += 12
        m := mej
        for k in [-8, -4, 4, 8]
            if (m + k >= a && m + k <= b)
                prueba(m + k)
        m := mej
        for k in [-2, 2]
            if (m + k >= a && m + k <= b)
                prueba(m + k)
        return mej
    }
    static Cierra() {
        this.va := false
        if this.h {
            this.Vacia()
            for b in this.cab
                DllCall("winmm\waveOutUnprepareHeader", "ptr", this.h, "ptr", b, "uint", 48)
            DllCall("winmm\waveOutClose", "ptr", this.h), this.h := 0, this.cab := []
        }
        this.w := 0
    }
}

; ══════════════════════════ ACTUALIZACIONES ═══════════════════════════
; Cada tanto (se elige en Ajustes) mira en GitHub cuál es el último release del programa. Solo avisa: instalar lo decide cada uno.
class Actualiza {
    static web := "https://esqueletonbxapp.netlify.app/", api := "https://api.github.com/repos/", gh := "https://github.com/", via := 1, clave := "", cada := "abrir", est := "", nueva := "", nov := "", arch := "", falla := "", cuando := "", h := 0, t0 := 0, manual := false
    static cadas := ["abrir", "hora", "dia", "semana", "nunca"], cadaT := ["Cada vez que lo abro", "Cada hora", "Una vez por día", "Una vez por semana", "Nunca"]
    static Repo => "EsqueletonBX/" RegExReplace(this.clave, "Modern[oa]$", "-$0")       ; Calculadora-Moderna, Bloc-Moderno, Grabadora-Moderna
    static Cfg => App.dir "\config.ini"
    static Temp => A_Temp "\" this.clave "-Instalador.exe"
    static Ini(clave, buscar := true) {
        this.clave := clave, this.cada := IniRead(this.Cfg, "actualizaciones", "cada", IniRead(this.Cfg, "actualizaciones", "sola", 1) = 0 ? "nunca" : "abrir"), this.cuando := IniRead(this.Cfg, "actualizaciones", "cuando", "")
        this.fMira := ObjBindMethod(this, "Mira"), v := IniRead(this.Cfg, "actualizaciones", "version", "")
        try FileDelete(this.Temp)                           ; el instalador de la actualización anterior
        if (v != App.version)
            this.Anota("version", App.version), v != "" && VerCompare(App.version, v) > 0 ? App.Aviso("Listo: se actualizó a la versión " App.version) : 0
        if !this.Cual
            this.cada := "abrir"
        if buscar
            SetTimer(ObjBindMethod(this, "Turno", true), -1200), SetTimer(ObjBindMethod(this, "Turno"), 3600000)
    }
    static Anota(k, v) {
        try DirCreate(App.dir), IniWrite(v, this.Cfg, "actualizaciones", k)
    }
    static Cual {                                           ; lugar de la opción elegida en la lista
        get {
            for k in this.cadas
                if (k = this.cada)
                    return A_Index
            return 0
        }
    }
    static Turno(abre := false) {                           ; ¿ya toca buscar?
        m := 99999
        if (this.cuando != "")                              ; vacía, AutoHotkey la toma como «ahora»
            try m := DateDiff(A_Now, this.cuando, "Minutes")
        if (abre && (p := IniRead(this.Cfg, "actualizaciones", "pendiente", "")) != "" && VerCompare(p, App.version) > 0)
            m := 99999                                      ; ya se había encontrado una y quedó sin instalar
        cada := Map("abrir", abre ? 0 : 1200, "hora", 55, "dia", 1200, "semana", 9900)
        if (this.cada != "nunca" && (m >= cada[this.cada] || m < 0) && !this.h)
            this.Busca()
    }
    static AlVolver() {                                     ; ya estaba abierto y se trajo adelante: cuenta como abrirlo
        if (this.cada = "abrir" && this.clave != "" && !this.h && (!this.t0 || A_TickCount - this.t0 >= 600000))
            this.Busca()                                    ; como mucho cada 10 minutos, para que GitHub no lo corte
    }
    static PonCada(i) => (this.cada := this.cadas[i], this.Anota("cada", this.cada), App.Refresca(), this.Turno())
    static DetCada => this.cada = "nunca" ? "Está apagado: podés buscarlas con el botón de arriba" : "Sin enviar datos tuyos. Solo avisa: vos elegís cuándo instalar"
    static Pide(via) {                                      ; 1: datos del release · 2: la página del último release, por si GitHub limita lo primero
        this.via := via
        try {
            this.h := ComObject("WinHttp.WinHttpRequest.5.1"), this.h.SetTimeouts(15000, 15000, 15000, 60000)
            this.h.Open("GET", via = 1 ? this.api this.Repo "/releases/latest" : this.gh this.Repo "/releases/latest", true)
            this.h.SetRequestHeader("User-Agent", this.clave "/" App.version), this.h.SetRequestHeader("Cache-Control", "no-cache")
            if (via = 1)
                this.h.SetRequestHeader("Accept", "application/vnd.github+json")
            this.h.Send(), this.t0 := A_TickCount, SetTimer(this.fMira, 200)
        } catch
            this.Mal("No se pudo conectar. Revisá internet")
        App.Refresca()
    }
    static Busca(manual := false, *) {
        if this.h
            return
        this.manual := manual, this.est := "busca", this.falla := "", this.Pide(1)
    }
    static Mal(t) {
        SetTimer(this.fMira, 0), this.h := 0, this.falla := t, this.est := this.nueva != "" ? "hay" : this.manual ? "falla" : "", App.Refresca()
        if (t != "" && this.manual && App.vista != "ajus")
            App.Aviso(t)
    }
    static Mira() {                                         ; espera sin trabar la ventana
        s := 0, t := ""
        try {
            this.h.WaitForResponse(0)
            try s := this.h.Status
        } catch
            return this.Mal("No se pudo conectar. Revisá internet")
        if (s = 200)
            try b := this.h.ResponseBody, t := Trim(StrGet(NumGet(ComObjValue(b), 8 + A_PtrSize, "ptr"), b.MaxIndex() + 1, "UTF-8"), " `t`r`n")
        if (!s || this.via = 1 && s = 200 && !(SubStr(t, -1) = "}" && InStr(t, '"body"'))) {      ; todavía no llegó, o llegó una parte
            if (A_TickCount - this.t0 > 25000)
                this.Mal(s ? "GitHub no trajo los datos esperados" : "Tardó demasiado. Probá de nuevo más tarde")
            return
        }
        SetTimer(this.fMira, 0), dir := ""
        try dir := this.h.Option[1]                         ; la dirección a la que llevó «latest» termina en el número de versión
        this.h := 0
        if (this.via = 1 && s = 200)
            return this.Lee(t)
        if (this.via = 1 && s != 404)
            return this.Pide(2)
        if (s = 200 && (RegExMatch(dir, "/releases/tag/([^/?#]*?(\d+(?:\.\d+)+))$", &v) || RegExMatch(t, "/\Q" this.Repo "\E/releases/tag/([^/?#`"&<> ]*?(\d+(?:\.\d+)+))[`"&]", &v)))
            return this.Compara(v[2], "", this.gh this.Repo "/releases/download/" v[1] "/" this.clave "-Instalador.exe")
        this.Mal(s = 404 || s = 200 ? "Todavía no hay versiones publicadas" : "GitHub no respondió bien (" s "). Probá más tarde")
    }
    static Lee(t) {
        if !RegExMatch(t, '"tag_name"\s*:\s*"[^"]*?(\d+(?:\.\d+)+)"', &v)
            return this.Mal("GitHub no trajo los datos esperados")
        u := RegExMatch(t, '"browser_download_url"\s*:\s*"([^"\\]+/' this.clave '-Instalador\.exe)"', &a) && InStr(a[1], this.gh this.Repo "/") = 1 ? a[1] : ""
        this.Compara(v[1], RegExMatch(t, '"body"\s*:\s*"((?:[^"\\]++|\\.)*+)"', &n) ? this.Renglon(n[1]) : "", u)
    }
    static Renglon(s) {                                     ; el primer renglón del texto del release, sin las marcas de formato
        for q in StrSplit(StrReplace(StrReplace(s, "\\", Chr(1)), "\r", "\n"), "\n") {
            while RegExMatch(q, "\\u([0-9a-fA-F]{4})", &u)
                q := StrReplace(q, u[0], Chr(Integer("0x" u[1])))
            q := StrReplace(StrReplace(StrReplace(q, '\"', '"'), "\/", "/"), Chr(1), "\")
            q := Trim(RegExReplace(RegExReplace(Trim(q), "^(?:#+|[-*•])\s+"), "\*\*|``"))
            if (q != "")
                return StrLen(q) > 100 ? RTrim(SubStr(q, 1, 99)) "…" : q
        }
        return ""
    }
    static Compara(v, nov, u) {
        this.cuando := A_Now, this.Anota("cuando", A_Now)
        if (u = "" || VerCompare(v, App.version) <= 0) {    ; sin instalador adjunto, todavía no está lista
            this.nueva := "", this.est := "dia", App.Refresca()
            return
        }
        this.Anota("pendiente", v), otra := this.nueva != v, this.nueva := v, this.nov := nov, this.arch := u, this.est := "hay", App.Refresca()
        if (!this.manual && otra)
            App.Aviso("Hay una versión nueva, la " v ". Tocá el botón de arriba para actualizar")
    }
    static Puesta => A_IsCompiled && InStr(A_ScriptFullPath, EnvGet("LOCALAPPDATA") "\Programs\") = 1
    static Instala(*) {
        if !this.Puesta {                                   ; se usa sin instalar: la baja de la página
            try Run(this.web)
            return
        }
        if (this.h || !App.PuedeCerrar())
            return
        this.manual := true, this.falla := "", this.est := "baja", this.h := 1, App.Refresca()
        SetTimer(() => this.Baja(), -50)                    ; primero que se vea «Descargando…»
    }
    static Baja() {
        try FileDelete(this.Temp)
        try Download("*0 " this.arch, this.Temp)      ; la ventana sigue respondiendo mientras baja
        catch
            return this.Mal("No se pudo descargar. Revisá internet")
        this.h := 0
        if !this.Sana(this.Temp) {
            try FileDelete(this.Temp)
            return this.Mal("La descarga llegó incompleta. Probá de nuevo más tarde")
        }
        if !App.PuedeCerrar()                               ; empezó a usarlo mientras bajaba
            return this.Mal("")
        try Run('"' this.Temp '" /silencioso /abrir')
        catch
            return this.Mal("Windows no dejó abrir el instalador")
        App.CierraYa()
    }
    static Sana(f) {                                        ; ¿es el instalador de esa versión, y está entero?
        try {
            b := FileRead(f, "RAW"), p := NumGet(b, 60, "uint"), n := NumGet(b, p + 6, "ushort"), s := p + 24 + NumGet(b, p + 20, "ushort"), fin := 0
            if (NumGet(b, 0, "ushort") != 0x5A4D || NumGet(b, p, "uint") != 0x4550)
                return false
            loop n
                fin := Max(fin, NumGet(b, s + (A_Index - 1) * 40 + 16, "uint") + NumGet(b, s + (A_Index - 1) * 40 + 20, "uint"))
            return b.Size >= fin && VerCompare(FileGetVersion(f), this.nueva ".0") = 0
        }
        return false
    }
    ; ── En la página de Ajustes ────────────────────────────────────────
    static Titulo => this.est = "hay" || this.est = "baja" ? "Versión " this.nueva " disponible" : this.est = "dia" ? "Tenés la última versión" : "Versión " App.version
    static Detalle {
        get {
            if (this.falla != "")
                return this.falla
            if (this.est = "hay")
                return this.nov != "" ? this.nov : "Tarda unos segundos y se vuelve a abrir sola"
            if (this.est = "baja")
                return "Cuando termine, se cierra y se vuelve a abrir ya actualizado"
            return this.cuando = "" ? "Todavía no se buscaron actualizaciones" : "Última búsqueda: " FormatTime(this.cuando, "dd/MM/yyyy HH:mm")
        }
    }
    ; botón arriba de la ventana, mientras haya una versión nueva. xd: borde derecho. Devuelve lo que ocupa
    static Arriba(xd, y, corto := false) {
        if (this.nueva = "" || App.vista = "ajus")
            return 0
        P := Tema.P, id := "act.p", oc := this.est = "baja", t := oc ? "Descargando…" : corto ? "Actualizar" : "Actualizar a la " this.nueva
        w := Ceil(Gfx.Mide(t, 13, "s")) + 24, x := xd - w
        App.Fondo(id, x, y, w, 26, 6, oc ? P.num : P.acento), Gfx.Texto(t, x, y - 1, w, 26, 13, oc ? P.texto3 : P.enAcento, 1, "s", true)
        App.Hit(id, x, y, w, 26, oc ? 0 : () => SetTimer(() => this.Instala(), -1))
        return w + 10
    }
    static Boton(x, y, w) {
        P := Tema.P, id := "act.b", hay := this.est = "hay", oc := this.h != 0
        t := this.est = "busca" ? "Buscando…" : this.est = "baja" ? "Descargando…" : hay ? "Actualizar ahora" : "Buscar actualizaciones"
        App.Fondo(id, x, y, w, 36, 6, hay ? P.acento : P.num), Gfx.Borde(x, y, w, 36, 6, P.borde), Gfx.Texto(t, x, y - 1, w, 36, 13.5, hay ? P.enAcento : oc ? P.texto3 : P.texto, 1, hay ? "s" : "n", true)
        App.Hit(id, x, y, w, 36, oc ? 0 : hay ? () => SetTimer(() => this.Instala(), -1) : () => this.Busca(true))
    }
}
; ══════════════════════════ DESPLAZAMIENTO SUAVE ══════════════════════
class Rueda {
    static meta := Map(), pos := Map(), puesto := Map(), anda := false, fn := 0, propio := false
    static tira := 0, fPre := 0                             ; tira: toda la página de Ajustes ya dibujada, a lo largo
    static Gira(k, d) {                                     ; k: lista o página · d: cuánto se mueve
        mx := App.lim[k].max, a := App.scr.Get(k, 0)
        if !App.animV {
            App.scr[k] := Max(0, Min(mx, a + d))
            if !this.Muestra(k)
                App.Refresca()
            return
        }
        if !this.meta.Has(k)
            App.scr[k] := a := Round(a * Gfx.esc) / Gfx.esc, this.meta[k] := a, this.pos[k] := a, this.puesto[k] := a
        this.meta[k] := Max(0, Min(mx, this.meta[k] + d))
        if this.anda
            return
        if !this.fn
            this.fn := ObjBindMethod(this, "Corre")
        this.anda := true, SetTimer(this.fn, -1)
    }
    static Ms() {
        static f := (DllCall("QueryPerformanceFrequency", "int64*", &q := 0), q)
        DllCall("QueryPerformanceCounter", "int64*", &t := 0)
        return t / f * 1000
    }
    static Corre() {                                        ; un paso por cada cuadro de la pantalla, hasta llegar
        Critical("Off")
        t := this.Ms() - 12, listo := true
        try while this.meta.Count {
            ah := this.Ms()
            if (App.sucio = "" || ah - t > 200)
                listo := this.Paso(Min(50, ah - t)), t := ah
            if listo
                try DllCall("dwmapi\DwmFlush")
            if (this.Ms() - ah < 4)                         ; sin composición de Windows no espera: se espera acá
                DllCall("Sleep", "uint", 7)
            Sleep(-1)                                       ; atiende la rueda, el mouse y el dibujo
        }
        this.meta.Clear(), this.anda := false, this.propio := true, App.Refresca(), this.propio := false
        if !this.fLibera
            this.fLibera := ObjBindMethod(this, "Libera")
        SetTimer(this.fLibera, -5000)                       ; cinco segundos sin deslizar: se tira la tira
    }
    static Paso(dt) {                                       ; devuelve si ya quedó en pantalla
        Critical
        cual := ""
        for k in this.meta.Clone() {
            if (!App.lim.Has(k) || App.scr.Get(k, 0) != this.puesto[k]) {      ; cambió de página, o se movió la barra con el mouse
                this.meta.Delete(k)
                continue
            }
            f := this.meta[k] - this.pos[k], mn := 1 / Gfx.esc, s := Max(mn, Abs(f) * (1 - Exp(-dt / 60)))      ; nunca menos de un píxel: así no se arrastra al llegar
            this.pos[k] := Abs(f) <= s ? this.meta[k] : this.pos[k] + (f > 0 ? s : -s)
            App.scr[k] := this.puesto[k] := Round(this.pos[k] * Gfx.esc) / Gfx.esc       ; en píxeles enteros, para que el texto no tiemble
            if (this.pos[k] = this.meta[k])
                this.meta.Delete(k)
            cual := k
        }
        r := cual = "" || this.meta.Count < 2 && this.Muestra(cual)
        if !r
            this.propio := true, App.Refresca(), this.propio := false
        Critical("Off")
        return r
    }
    ; ── Ajustes: la página se dibuja entera una vez, y al moverla solo se copia el pedazo que se ve ──
    static Vence() {                                        ; algo cambió: la próxima vez se vuelve a dibujar
        if this.propio
            return
        if (this.tira && App.vista != "ajus")
            this.Suelta(), SetTimer(ObjBindMethod(Gfx, "Recorta"), -1000)
        if this.tira
            this.tira.ok := false
        if (App.vista = "ajus" && this.tira) {              ; solo si se está usando: entrar a Ajustes no la arma
            if !this.fPre
                this.fPre := ObjBindMethod(this, "Antes")
            SetTimer(this.fPre, -150)
        }
    }
    ; la tira ocupa varios MB: si no se desliza por un rato, se tira y se devuelve la memoria
    static fLibera := 0
    static Libera() {
        if (this.anda || App.arrastre || !this.tira)
            return
        this.Suelta(), Gfx.Recorta()
    }
    static Antes() {                                        ; la prepara apenas hay un momento libre
        if (App.vista != "ajus" || App.arrastre)
            return
        if (App.sucio != "" || App.pintando)
            SetTimer(this.fPre, -150)
        else if this.Puede("ajus")
            this.Prepara()
    }
    static Puede(k) => k = "ajus" && App.vista = "ajus" && !App.pintando && !App.pop && !(App.HasOwnProp("dlg") && App.dlg) && App.avisoT = ""
        && Tema.material != "HyperGlass" && Gfx.g && App.escUsada = Gfx.esc && App.lim.Has(k) && App.lim[k].max > 0
    static Suelta() {
        if (t := this.tira)
            this.tira := 0, DllCall("gdiplus\GdipDeleteGraphics", "ptr", t.g), DllCall("gdiplus\GdipDisposeImage", "ptr", t.bmp), DllCall("SelectObject", "ptr", t.hdc, "ptr", t.viejo), DllCall("DeleteObject", "ptr", t.hbm), DllCall("DeleteDC", "ptr", t.hdc)
    }
    static Prepara() {
        Critical
        L := App.lim["ajus"], e := Gfx.esc, w := Gfx.w, alto := Gfx.h + Ceil(L.max * e) + 1
        if ((t := this.tira) && t.ok && t.w = w && t.esc = e && t.y = L.y && t.max = L.max && t.x = L.x)
            return true
        if (w * alto > 30000000 || App.pintando)
            return false
        P := ["g", "hdc", "hbm", "viejo", "bmp", "w", "h"], g0 := {}, t := this.tira
        for n in P
            g0.%n% := Gfx.%n%
        if (t && (t.w != w || t.h != alto || t.esc != e))
            this.Suelta(), t := 0
        l0 := App.lim, s0 := App.scr["ajus"], so := App.sobre, an := App.anim, sg := App.sigue, h0 := App.hitsN, c0 := App.clips, z0 := App.HasOwnProp("zona") ? App.zona : 0, l1 := App.lim.Clone(), ap := App.HasOwnProp("pildora") ? [App.altoPrev, App.pildora] : 0
        l1["ajus"] := {x: L.x, y: L.y, w: L.w, h: L.h, max: 0}
        App.pintando := true                                ; un dibujo que llegue mientras tanto espera su turno
        try {
            if t {
                for n in P
                    Gfx.%n% := t.%n%
            } else
                Gfx.g := 0, Gfx.Lienzo(w, alto)
            App.lim := l1, App.scr["ajus"] := 0, App.sobre := "", App.anim := Map()
            App.Pinta(w / e, alto / e, [L.x, L.y, L.w, alto / e - L.y])
            DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1), DllCall("GdiFlush")
            t := {ok: true, esc: e, x: L.x, y: L.y, max: L.max}
            for n in P
                t.%n% := Gfx.%n%
            this.tira := t
        } finally {
            for n in P
                Gfx.%n% := g0.%n%
            App.lim := l0, App.scr["ajus"] := s0, App.sobre := so, App.anim := an, App.sigue := sg, App.hitsN := h0, App.clips := c0, App.zona := z0, App.pintando := false
            if ap
                App.altoPrev := ap[1], App.pildora := ap[2]
            if App.repinta                                  ; llegó un pedido de dibujo mientras tanto
                App.repinta := false, this.propio := true, App.Refresca(), this.propio := false
        }
        return true
    }
    static Muestra(k) {                                     ; copia a la ventana el pedazo que corresponde
        if (!this.Puede(k) || App.sucio != "" || !this.Prepara())
            return false
        Critical
        t := this.tira, L := App.lim[k], e := Gfx.esc, sc := Round(App.scr[k] * e)
        x := Ceil((L.x + 12) * e), y := Round(L.y * e), w := Round((L.x + L.w) * e) - x, h := Round((L.y + L.h) * e) - y
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1)
        DllCall("BitBlt", "ptr", Gfx.hdc, "int", x, "int", y, "int", w, "int", h, "ptr", t.hdc, "int", x, "int", y + sc, "uint", 0xCC0020)
        DllCall("GdiFlush")
        al := Max(24, L.h * L.h / (L.h + L.max)), an := App.presion = "barra." k || App.sobre = "barra." k ? 6 : 3
        Gfx.Caja(L.x + L.w - 4 - an, L.y + 3 + (L.h - 6 - al) * App.scr[k] / L.max, an, al, an / 2, Tema.P.texto3)
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1), DllCall("GdiFlush")
        this.Botones(L, App.scr[k])
        dc := DllCall("GetDC", "ptr", App.hwnd, "ptr"), de := Tema.falso ? Papel.Junta(x, y, w, h) : Gfx.hdc
        DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", w, "int", h, "ptr", de, "int", x, "int", y, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", App.hwnd, "ptr", dc)
        if !this.fLibera                                    ; también al arrastrar la barra: si después no se usa, se tira
            this.fLibera := ObjBindMethod(this, "Libera")
        SetTimer(this.fLibera, -5000)
        return true
    }
    static Botones(L, s) {                                  ; los botones se corren junto con el dibujo
        d := s - (L.HasOwnProp("va") ? L.va : L.s0), L.va := s
        if !d
            return
        q := []
        for z in App.hits {
            if (z.x >= L.x + 18 && z.x + z.w <= L.x + L.w - 14 && z.y >= L.y && z.y < L.y + L.h) {
                b := Min(L.y + L.h, z.y + z.h - d), z.y := Max(L.y, z.y - d), z.h := b - z.y
                if (z.h <= 0) {
                    App.rects.Delete(z.id)
                    continue
                }
                App.rects[z.id] := [z.x, z.y, z.w, z.h]
            }
            q.Push(z)
        }
        App.hits := q
    }
}
; ══════════════════════════ IDIOMA DE LA INTERFAZ ════════════════════════
; Los textos se escriben en español en todo el programa y se traducen al dibujarlos.
; Lo que escribe la persona (documentos, nombres de archivo, búsquedas) nunca pasa por acá.
class Lengua {
    static lang := "es", en := Map(), pat := [], falta := 0
    static nombres := ["Español", "English"], codigos := ["es", "en"]
    static Sistema() {                                      ; español si Windows está en español; si no, inglés
        id := 0
        try id := DllCall("GetUserDefaultUILanguage", "ushort")
        return (id & 0x3FF) = 0x0A ? "es" : "en"
    }
    static Pon(c) {
        this.lang := c = "en" ? "en" : "es", this.ya.Clear()
        if (this.lang = "en" && !this.en.Count)            ; la lista se carga recién cuando hace falta
            LenguaEn.Carga()
    }
    static ya := Map()                                      ; lo que ya se tradujo con un patrón, o que no tiene traducción
    static Tr(s) {
        if (this.lang = "es" || !(s is String) || s = "")
            return s
        if this.en.Has(s)
            return this.en[s]
        if this.ya.Has(s)
            return this.ya[s]
        r := s
        if RegExMatch(s, "[A-Za-zÁÉÍÓÚáéíóúñÑ]")             ; los números solos no se traducen
            for p in this.pat                               ; textos armados con datos: «Lín 3, Col 5», «¿Reemplazar «nota.txt»?»
                if RegExMatch(s, p[1], &m) {
                    r := p[2] is String ? RegExReplace(s, p[1], p[2]) : p[2](m)
                    break
                }
        if (r == s && this.falta && RegExMatch(s, "[a-zA-ZáéíóúñÁÉÍÓÚÑ]{3}"))   ; solo para las pruebas: anota lo que falta traducir
            this.falta[s] := 1
        if (this.ya.Count > 3000)
            this.ya.Clear()
        return this.ya[s] := r
    }
    static Lineas(s) {                                      ; un texto de varios renglones: cada uno por separado
        if (this.lang = "es" || !InStr(s, "`n"))
            return this.Tr(s)
        r := ""
        loop parse s, "`n"
            r .= (A_Index = 1 ? "" : "`n") this.Tr(A_LoopField)
        return r
    }
}
Tr(s) => Lengua.Tr(s)

; ══════════════════════════ TRADUCCIONES AL INGLÉS ════════════════════════
; Se genera con act/hace_en.py a partir de act/en_comun.py y en.py: no editar a mano.
class LenguaEn {
    static Carga() {
        m := Lengua.en, p := Lengua.pat
        m["Sistema"] := "System"
        m["Oscuro"] := "Dark"
        m["Claro"] := "Light"
        m["Acrílico"] := "Acrylic"
        m["Sólido"] := "Solid"
        m["Predeterminado"] := "Default"
        m["Grafito"] := "Graphite"
        m["Más transparente"] := "More transparent"
        m["Más opaco"] := "More opaque"
        m["Nítido"] := "Sharp"
        m["Suave"] := "Smooth"
        m["Automático"] := "Automatic"
        m["Fondo de pantalla"] := "Wallpaper"
        m["Celeste"] := "Sky blue"
        m["Menta"] := "Mint"
        m["Violeta"] := "Violet"
        m["Rosa"] := "Pink"
        m["Naranja"] := "Orange"
        m["Rojo"] := "Red"
        m["Amarillo"] := "Yellow"
        m["Sistema (el de Windows)"] := "System (the Windows one)"
        m["Ajustes"] := "Settings"
        m["Actualizaciones"] := "Updates"
        m["Apariencia"] := "Appearance"
        m["Idioma"] := "Language"
        m["Idioma de los menús y botones"] := "Language of menus and buttons"
        m["Buscar actualizaciones automáticamente"] := "Check for updates automatically"
        m["Material de la ventana"] := "Window material"
        m["Origen del efecto"] := "Effect source"
        m["Todos los materiales, menos Sólido, muestran tu fondo desenfocado"] := "All materials except Solid show your blurred wallpaper"
        m["Automático elige lo mejor para cada material"] := "Automatic chooses the best for each material"
        m["Tono liso, sin transparencia"] := "Plain color, no transparency"
        m["Tono liso: tu Windows no está mostrando la transparencia"] := "Plain color: your Windows is not showing transparency"
        m["Dibujado por el programa con tu fondo de pantalla"] := "Drawn by the app using your wallpaper"
        m["Dibujado por Windows"] := "Drawn by Windows"
        m["Color de fondo"] := "Background color"
        m["El de cada material, o el gris azulado del tema graphite de rustyfiles"] := "Each material's own, or the bluish gray of rustyfiles' graphite theme"
        m["Se nota en el tema oscuro y con el fondo liso"] := "Noticeable in the dark theme with a plain background"
        m["Transparencia"] := "Transparency"
        m["Con este material no cambia nada: el fondo es liso"] := "With this material it changes nothing: the background is plain"
        m["Cuánto se ve lo que hay detrás"] := "How much of what is behind shows through"
        m["Tema"] := "Theme"
        m["Oscuro, claro o el que use Windows"] := "Dark, light or whatever Windows uses"
        m["Color de acento"] := "Accent color"
        m["Tamaño de la interfaz"] := "Interface size"
        m["Agranda o achica menús y botones"] := "Makes menus and buttons bigger or smaller"
        m["Letra de los menús"] := "Menu font"
        m["Nítido usa el ClearType de Windows cuando el fondo es liso"] := "Sharp uses Windows ClearType when the background is plain"
        m["Animaciones"] := "Animations"
        m["Al minimizar, maximizar y pasar el mouse"] := "When minimizing, maximizing and hovering"
        m["Hecho por EsqueletonBX con AutoHotkey 2.0.35. No necesitás instalar AutoHotkey para usarlo."] := "Made by EsqueletonBX with AutoHotkey 2.0.35. You don't need to install AutoHotkey to use it."
        m["Abrir Configuración"] := "Open Settings"
        m["No se pudo abrir Configuración"] := "Couldn't open Settings"
        m["Te lleva a Configuración. Windows pide que lo elijas vos"] := "Takes you to Windows Settings. Windows asks you to choose it yourself"
        m["Siempre visible"] := "Always on top"
        m["Siempre visible: activado"] := "Always on top: on"
        m["Siempre visible: desactivado"] := "Always on top: off"
        m["Aceptar"] := "OK"
        m["Cancelar"] := "Cancel"
        m["Cerrar"] := "Close"
        m["Guardar"] := "Save"
        m["Minimizar"] := "Minimize"
        m["Maximizar"] := "Maximize"
        m["Restaurar"] := "Restore"
        m["Primero respondé la pregunta que está abierta"] := "First answer the open question"
        m["Cada vez que lo abro"] := "Every time I open it"
        m["Cada hora"] := "Every hour"
        m["Una vez por día"] := "Once a day"
        m["Una vez por semana"] := "Once a week"
        m["Nunca"] := "Never"
        m["Está apagado: podés buscarlas con el botón de arriba"] := "It's off: you can check with the button above"
        m["Sin enviar datos tuyos. Solo avisa: vos elegís cuándo instalar"] := "Sends none of your data. It only lets you know: you choose when to install"
        m["No se pudo conectar. Revisá internet"] := "Couldn't connect. Check your internet"
        m["GitHub no trajo los datos esperados"] := "GitHub didn't return the expected data"
        m["Tardó demasiado. Probá de nuevo más tarde"] := "It took too long. Try again later"
        m["Todavía no hay versiones publicadas"] := "No versions published yet"
        m["No se pudo descargar. Revisá internet"] := "Couldn't download. Check your internet"
        m["La descarga llegó incompleta. Probá de nuevo más tarde"] := "The download was incomplete. Try again later"
        m["Windows no dejó abrir el instalador"] := "Windows didn't allow opening the installer"
        m["Tenés la última versión"] := "You have the latest version"
        m["Tarda unos segundos y se vuelve a abrir sola"] := "It takes a few seconds and reopens by itself"
        m["Cuando termine, se cierra y se vuelve a abrir ya actualizado"] := "When it's done, it closes and reopens already updated"
        m["Todavía no se buscaron actualizaciones"] := "Updates haven't been checked yet"
        m["Descargando…"] := "Downloading…"
        m["Actualizar"] := "Update"
        m["Buscando…"] := "Checking…"
        m["Actualizar ahora"] := "Update now"
        m["Buscar actualizaciones"] := "Check for updates"
        m["Vidrio en vivo: se ve lo que hay detrás de la ventana"] := "Live glass: shows what is behind the window"
        m["Ver lo que hay detrás"] := "Show what is behind"
        m["Tu Windows no lo permite: se ve el fondo de pantalla"] := "Your Windows doesn't allow it: the wallpaper is shown"
        m["En vivo: íconos y ventanas de atrás"] := "Live: icons and windows behind"
        m["Solo el fondo de pantalla. La ventana sale en las capturas"] := "Only the wallpaper. The window appears in screenshots"
        m["Escarcha"] := "Frost"
        m["Cuánto se desenfoca lo que hay detrás"] := "How much what is behind is blurred"
        m["Tinte"] := "Tint"
        m["Oscurece o aclara el vidrio para que se lea bien"] := "Darkens or lightens the glass so text is easy to read"
        m["Refracción de bordes"] := "Edge refraction"
        m["Los bordes curvan lo de atrás, como un vidrio grueso"] := "The edges bend what is behind, like thick glass"
        m["Saturación de color"] := "Color saturation"
        m["Colores más apagados o más vivos"] := "Duller or more vivid colors"
        m["Capa de superficie"] := "Surface layer"
        m["Un velo claro y parejo por encima del vidrio"] := "An even, light veil over the glass"
        m["Sin refracción si está maximizada"] := "No refraction when maximized"
        m["Desactiva la refracción de bordes en las ventanas maximizadas"] := "Turns off edge refraction on maximized windows"
        m["Congelar el vidrio cuando no esté al frente"] := "Freeze the glass when not in front"
        m["Se actualiza solo mientras la ventana está adelante. Gasta menos"] := "Updates only while the window is in front. Uses less power"
        m["Configuración de HyperGlass"] := "HyperGlass settings"
        m["Los cambios se ven al instante"] := "Changes show instantly"
        m["Restablecer valores"] := "Reset to defaults"
        m["Cuánto se desenfoca. En 0 es transparente"] := "How much it blurs. At 0 it is clear"
        m["Cuánto tono del tema va encima del vidrio"] := "How much theme tone goes over the glass"
        m["Cuánto desvían los bordes lo de atrás"] := "How much the edges bend what is behind"
        m["Qué tan intensos se ven los colores"] := "How intense the colors look"
        m["Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"] := "How much the surfaces cover the glass. Too low is hard to read"
        m["Guarda la última imagen y gasta menos"] := "Keeps the last image and uses less power"
        m["Actualizar el vidrio al arrastrar"] := "Update the glass while dragging"
        m["Copia lo de atrás en cada movimiento. Puede quedar atrasado"] := "Copies what is behind on every move. It may lag behind"
        m["Mientras arrastrás, el fondo queda quieto y se actualiza al soltar"] := "While dragging, the background stays still and updates on release"
        m["Motor del vidrio"] := "Glass engine"
        m["Propio"] := "Own"
        m["Windows: fluido al arrastrar, con menos ajustes"] := "Windows: smooth when dragging, fewer settings"
        m["Windows no muestra transparencias: se usa el propio"] := "Windows isn't showing transparency: the app's own glass is used"
        m["Propio: todos los ajustes, quieto al arrastrar"] := "Own: all settings, still while dragging"
        m["Los efectos de transparencia de Windows están apagados: se usa el propio"] := "Windows transparency effects are off: the app's own glass is used"
        m["El origen del efecto no está en Automático: se usa el propio"] := "The effect source isn't Automatic: the app's own glass is used"
        m["Gris acrílico liso, igual que en rustyfiles"] := "Plain acrylic gray, same as rustyfiles"
        m["Primero detené la grabación"] := "Stop the recording first"
        m["Esperá a que termine de guardarse"] := "Wait until it finishes saving"
        m["Estás grabando"] := "You're recording"
        m["¿Guardamos lo que grabaste hasta ahora y cerramos?"] := "Save what you recorded so far and close?"
        m["Guardar y cerrar"] := "Save and close"
        m["Seguir grabando"] := "Keep recording"
        m["Micrófono"] := "Microphone"
        m["Sonido de la PC"] := "PC sound"
        m["Micrófono y sonido de la PC"] := "Microphone and PC sound"
        m["Predeterminado de Windows"] := "Windows default"
        m["Grabación"] := "Recording"
        m[" (recorte)"] := " (trimmed)"
        m["Windows no deja usar el micrófono"] := "Windows doesn't allow using the microphone"
        m["El permiso está apagado. En Configuración activá «Acceso al micrófono» y «Permitir que las aplicaciones de escritorio accedan al micrófono»."] := "The permission is off. In Settings turn on “Microphone access” and “Let desktop apps access your microphone”."
        m["No hay micrófono"] := "No microphone"
        m["Windows no encontró parlantes ni auriculares para escuchar lo que suena en la PC."] := "Windows didn't find speakers or headphones to hear what plays on the PC."
        m["Conectá un micrófono, o elegí «Sonido de la PC» para grabar lo que se escucha en los parlantes."] := "Connect a microphone, or choose “PC sound” to record what plays on the speakers."
        m["El micrófono está ocupado"] := "The microphone is busy"
        m["Otro programa lo está usando solo para él. Cerralo y volvé a probar."] := "Another program is using it exclusively. Close it and try again."
        m["No se pudo empezar a grabar"] := "Couldn't start recording"
        m["Fue muy corta: no se guardó nada"] := "It was too short: nothing was saved"
        m["¿Descartar la grabación?"] := "Discard the recording?"
        m["Descartar"] := "Discard"
        m["Grabación recuperada"] := "Recovered recording"
        m["Había una grabación sin terminar: se está recuperando"] := "There was an unfinished recording: recovering it"
        m["Marca quitada"] := "Marker removed"
        m["Se desconectó el micrófono. Lo grabado se guardó"] := "The microphone was disconnected. What was recorded was saved"
        m["No se pudo guardar"] := "Couldn't save"
        m["No se pudo guardar en la carpeta"] := "Couldn't save to the folder"
        m["Lo grabado no se perdió: se va a volver a intentar la próxima vez que abras el programa."] := "The recording wasn't lost: it will be retried the next time you open the app."
        m["Lo grabado no se perdió: elegí otra carpeta en Ajustes y volvé a abrir el programa."] := "The recording wasn't lost: choose another folder in Settings and reopen the app."
        m["Se copió 1 archivo a tu carpeta"] := "Copied 1 file to your folder"
        m["Solo se pueden traer audios M4A, MP3, WMA, FLAC, WAV o AAC"] := "Only M4A, MP3, WMA, FLAC, WAV or AAC audio can be added"
        m["No quedaría nada"] := "Nothing would be left"
        m["Quitar la parte marcada"] := "Remove the selected part"
        m["Conservar solo la parte marcada"] := "Keep only the selected part"
        m["Guardar una copia"] := "Save a copy"
        m["Reemplazar"] := "Replace"
        m["Cambiar el nombre"] := "Rename"
        m["Ya hay una grabación con ese nombre"] := "There is already a recording with that name"
        m["No se pudo cambiar el nombre. Puede estar abierta en otro programa"] := "Couldn't rename it. It may be open in another program"
        m["Va a la Papelera de reciclaje. Desde ahí la podés recuperar."] := "It goes to the Recycle Bin. You can restore it from there."
        m["Borrar"] := "Delete"
        m["No se pudo borrar. Puede estar abierta en otro programa"] := "Couldn't delete it. It may be open in another program"
        m["No se pudo abrir la carpeta"] := "Couldn't open the folder"
        m["Windows no lo pudo abrir"] := "Windows couldn't open it"
        m["Copiada: pegala con Ctrl+V en un chat, un correo o una carpeta"] := "Copied: paste it with Ctrl+V in a chat, an email or a folder"
        m["No se pudo copiar"] := "Couldn't copy"
        m["M4A (AAC), liviano y compatible"] := "M4A (AAC), light and compatible"
        m["MP3, para cualquier aparato"] := "MP3, for any device"
        m["WMA, de Windows"] := "WMA, Windows' own"
        m["FLAC, sin pérdida"] := "FLAC, lossless"
        m["WAV, sin comprimir"] := "WAV, uncompressed"
        m["Elegí otro nombre: esa es la grabación original"] := "Choose another name: that's the original recording"
        m["Pausar"] := "Pause"
        m["Reproducir"] := "Play"
        m["Espacio"] := "Space"
        m["Recortar"] := "Trim"
        m["Poner una marca acá"] := "Add a marker here"
        m["Cambiar el nombre…"] := "Rename…"
        m["Copiar el archivo"] := "Copy the file"
        m["Exportar en otro formato"] := "Export in another format"
        m["Mostrar en la carpeta"] := "Show in folder"
        m["Supr"] := "Del"
        m["Más nuevas primero"] := "Newest first"
        m["Más viejas primero"] := "Oldest first"
        m["Por nombre"] := "By name"
        m["Más largas primero"] := "Longest first"
        m["Micrófono predeterminado de Windows"] := "Windows default microphone"
        m["Probar el micrófono…"] := "Test the microphone…"
        m["Otro programa ya usa Ctrl+Alt+G"] := "Another program already uses Ctrl+Alt+G"
        m["¿Dónde se guardan las grabaciones?"] := "Where are recordings saved?"
        m["Ajustes (Ctrl+,)"] := "Settings (Ctrl+,)"
        m["Ordenar la lista"] := "Sort the list"
        m["Recortar (Ctrl+T)"] := "Trim (Ctrl+T)"
        m["Copiar el archivo (Ctrl+C)"] := "Copy the file (Ctrl+C)"
        m["Borrar (Supr)"] := "Delete (Del)"
        m["Más opciones"] := "More options"
        m["Cambiar el nombre (F2)"] := "Rename (F2)"
        m["Velocidad"] := "Speed"
        m["Poner o quitar una marca (M)"] := "Add or remove a marker (M)"
        m["Marca anterior, o el principio"] := "Previous marker, or the start"
        m["Marca siguiente"] := "Next marker"
        m["Atrasar (←)"] := "Back (←)"
        m["Adelantar (→)"] := "Forward (→)"
        m["Reproducir o pausar (Espacio)"] := "Play or pause (Space)"
        m["Acercar (rueda del mouse)"] := "Zoom in (mouse wheel)"
        m["Alejar"] := "Zoom out"
        m["Marcar este momento (M)"] := "Mark this moment (M)"
        m["Pausar o seguir (Espacio)"] := "Pause or resume (Space)"
        m["Detener y guardar (Ctrl+R)"] := "Stop and save (Ctrl+R)"
        m["Buscar"] := "Search"
        m["No hay grabaciones con ese nombre"] := "No recordings with that name"
        m["Todavía no hay grabaciones"] := "No recordings yet"
        m["Micrófono + PC"] := "Microphone + PC"
        m["Micrófono predeterminado"] := "Default microphone"
        m["Detener"] := "Stop"
        m["Grabar"] := "Record"
        m["Preparate…"] := "Get ready…"
        m["Nueva grabación"] := "New recording"
        m["¿Qué querés grabar?"] := "What do you want to record?"
        m["Tu voz"] := "Your voice"
        m["La PC"] := "The PC"
        m["Lo que se escucha"] := "What plays"
        m["Los dos juntos"] := "Both together"
        m["Llamadas y clases"] := "Calls and classes"
        m["Terminar"] := "Finish"
        m["Probar"] := "Test"
        m["Silenciado"] := "Muted"
        m["Volumen"] := "Volume"
        m["No se encontró ningún micrófono"] := "No microphone was found"
        m["Está saturando: bajá el volumen"] := "It's clipping: lower the volume"
        m["Hablá normal: la barra tiene que llegar cerca del medio"] := "Speak normally: the bar should reach about the middle"
        m["Tocá Probar para ver si el micrófono te escucha"] := "Click Test to see if the microphone hears you"
        m["Graba todo lo que suena en los parlantes o auriculares: videos, música, juegos y llamadas."] := "Records everything that plays on the speakers or headphones: videos, music, games and calls."
        m["Usá auriculares, así el micrófono no toma los parlantes."] := "Use headphones so the microphone doesn't pick up the speakers."
        m["Estéreo"] := "Stereo"
        m["Cambiar"] := "Change"
        m["En pausa"] := "Paused"
        m["Silencio: esperando que haya sonido"] := "Silence: waiting for sound"
        m["Grabando"] := "Recording"
        m["1 marca"] := "1 marker"
        m["Arrastrá los bordes. Con la rueda del mouse acercás."] := "Drag the edges. Zoom with the mouse wheel."
        m["Conservar"] := "Keep"
        m["Quitar"] := "Remove"
        m["Quitar la marca"] := "Remove the marker"
        m["No se puede abrir esta grabación"] := "This recording can't be opened"
        m["Formato"] := "Format"
        m["Liviano y se abre en cualquier lado. Recomendado"] := "Light and opens anywhere. Recommended"
        m["Lo aceptan hasta los aparatos más viejos"] := "Even the oldest devices accept it"
        m["El formato de Windows"] := "Windows' own format"
        m["Sin pérdida, ocupa la mitad que WAV"] := "Lossless, takes half the space of WAV"
        m["Sin comprimir: unos 11 MB por minuto en estéreo"] := "Uncompressed: about 11 MB per minute in stereo"
        m["Calidad"] := "Quality"
        m["Este formato siempre guarda la máxima"] := "This format always saves the maximum"
        m["En M4A el máximo de Windows es 192 kbps"] := "In M4A Windows' maximum is 192 kbps"
        m["Más calidad, archivos más grandes"] := "More quality, bigger files"
        m["Voz · 96 kbps"] := "Voice · 96 kbps"
        m["Buena · 128 kbps"] := "Good · 128 kbps"
        m["Alta · 192 kbps"] := "High · 192 kbps"
        m["Máxima · 320 kbps"] := "Maximum · 320 kbps"
        m["Canales"] := "Channels"
        m["Mono ocupa la mitad en WAV y alcanza para la voz"] := "Mono takes half the space in WAV and is enough for voice"
        m["Cuenta regresiva"] := "Countdown"
        m["Tiempo para prepararte antes de que empiece"] := "Time to get ready before it starts"
        m["3 segundos"] := "3 seconds"
        m["5 segundos"] := "5 seconds"
        m["10 segundos"] := "10 seconds"
        m["15 segundos"] := "15 seconds"
        m["30 segundos"] := "30 seconds"
        m["Detener sola"] := "Stop by itself"
        m["Para no olvidarte la grabación prendida"] := "So you don't leave it recording"
        m["A los 5 minutos"] := "After 5 minutes"
        m["A los 15 minutos"] := "After 15 minutes"
        m["A los 30 minutos"] := "After 30 minutes"
        m["A la hora"] := "After 1 hour"
        m["A las 2 horas"] := "After 2 hours"
        m["A las 3 horas"] := "After 3 hours"
        m["Saltear silencios"] := "Skip silences"
        m["Deja de grabar mientras no hay sonido y sigue sola"] := "Stops recording while there is no sound and resumes by itself"
        m["Grabar desde cualquier programa"] := "Record from any program"
        m["Ctrl+Alt+G empieza y detiene, aunque la ventana esté minimizada"] := "Ctrl+Alt+G starts and stops, even if the window is minimized"
        m["Archivos"] := "Files"
        m["Carpeta"] := "Folder"
        m["Cambiar…"] := "Change…"
        m["Abrir al terminar"] := "Open when done"
        m["Muestra la grabación recién hecha para escucharla"] := "Shows the new recording so you can listen to it"
        m["Reproducción"] := "Playback"
        m["Atrasar y adelantar"] := "Back and forward"
        m["Cuánto saltan los botones y las flechas"] := "How far the buttons and arrows jump"
        m["La ventana queda por encima de las demás"] := "The window stays above the others"
        p.Push(["^Se pierden los (.+) que grabaste\. No se puede recuperar\.$", "The $1 you recorded will be lost. It can't be recovered."])
        p.Push(["^Había (\d+) grabaciones sin terminar: se están recuperando$", "There were $1 unfinished recordings: recovering them"])
        p.Push(["^Marca (\d+) en (.+)$", "Marker $1 at $2"])
        p.Push(["^Marca en (.+)$", "Marker at $1"])
        p.Push(["^Se cortó la grabación: (.*)\. Lo grabado se guardó$", "The recording stopped: $1. What was recorded was saved"])
        p.Push(["^Llegó al límite de (\d+) minutos y se guardó$", "It reached the $1-minute limit and was saved"])
        p.Push(["^Windows no pudo guardar en (\w+): quedó en WAV$", "Windows couldn't save in $1: it was kept as WAV"])
        p.Push(["^Exportado: (.*)$", "Exported: $1"])
        p.Push(["^Se copiaron (\d+) archivos a tu carpeta$", "Copied $1 files to your folder"])
        p.Push(["^Está dañada, o tu Windows no reconoce ese tipo de audio (.*)$", "It's damaged, or your Windows doesn't recognize that kind of audio $1"])
        p.Push(["^La grabación queda en (.+)\. Si reemplazás la original, la anterior va a la Papelera de reciclaje\.$", "The recording will last $1. If you replace the original, the old one goes to the Recycle Bin."])
        p.Push(["^¿Borrar «(.*)»\?$", "Delete “$1”?"])
        p.Push(["^Exportar en (\w+)$", "Export as $1"])
        p.Push(["^Hoy (.+)$", "Today $1"])
        p.Push(["^Ayer (.+)$", "Yesterday $1"])
        p.Push(["^Guardando antes de cerrar… (.+)$", "Saving before closing… $1"])
        p.Push(["^Guardando… (.+)$", "Saving… $1"])
        p.Push(["^Abriendo… (.+)$", "Opening… $1"])
        p.Push(["^(\w+)( · \d+ kbps)? · (Mono|Estéreo)$", (m) => m[1] m[2] " · " (m[3] = "Mono" ? "Mono" : "Stereo")])
        p.Push(["^(\d+) marcas$", "$1 markers"])
        p.Push(["^Se aplican al instante y quedan guardados\.  ·  Versión (.+)$", "They apply instantly and are saved.  ·  Version $1"])
        p.Push(["^(.+)  ·  (M4A|MP3|WMA|FLAC|WAV)$", (m) => Tr(m[1]) "  ·  " m[2]])
        p.Push(["^Acrílico de Windows (\d+) \(compilación (\d+)\)$", "Windows $1 acrylic (build $2)"])
        p.Push(["^Esta versión de Windows \(compilación (\d+)\) no lo tiene: se usa el propio$", "This Windows version (build $1) doesn't have it: the app's own glass is used"])
        p.Push(["^Listo: se actualizó a la versión (.+)$", "Done: updated to version $1"])
        p.Push(["^GitHub no respondió bien \((.+)\)\. Probá más tarde$", "GitHub didn't respond properly ($1). Try again later"])
        p.Push(["^Hay una versión nueva, la (.+)\. Tocá el botón de arriba para actualizar$", "Version $1 is out. Click the button at the top to update"])
        p.Push(["^Versión (.+) disponible$", "Version $1 available"])
        p.Push(["^Versión (.+)$", "Version $1"])
        p.Push(["^Última búsqueda: (.+)$", "Last check: $1"])
        p.Push(["^Actualizar a la (.+)$", "Update to $1"])
        p.Push(["^Algo falló y quedó anotado: (.*)$", "Something went wrong and was logged: $1"])
        p.Push(["^Los cambios se aplican al instante y quedan guardados\.  ·  Versión (.+)$", "Changes apply instantly and are saved.  ·  Version $1"])
        p.Push(["^(\d+) %$", "$1 %"])
    }
}
; ══════════════════════════ APLICACIÓN ════════════════════════════════
class App {
    static nombre := "Grabadora Moderna", version := "1.3.0", dir := A_AppData "\GrabadoraModerna", interno := "GrabadoraModerna·Principal"
    static vista := "edit", eds := Map(), foco := "", hits := [], hitsN := [], clips := [], sobre := "", presion := ""
    static anim := Map(), scr := Map(), lim := Map(), limV := Map(), pop := 0, dlg := 0, avisoT := "", parpadeo := true, fijada := false
    static activa := true, arrastre := 0, tPrev := 0, cursorI := false, hwnd := 0, maxi := false, mx := 0, my := 0, dt := 16
    static sigue := false, animando := false, escUsada := 0, pintando := false, repinta := false, sucio := "todo", previo := "", rects := Map(), zona := 0
    static animV := true, escala := 100, dpi := 96, listo := false
    ; ajustes de grabación
    static modo := 1, mic := "", fmt := "m4a", calidad := 192, canales := 2, cuenta := 0, saltea := false, limite := 0, global := false, salto := 10, carpeta := "", orden := 1, vol := 100, autoSel := true
    ; estado
    static items := [], vistos := [], sel := "", w := 0, dec := 0, prev := "", malo := "", autoT := false, v0 := 0, v1 := 0, rec := 0, barC := "", bars := []
    static marcas := Map(), durs := Map(), firma := "", trab := [], faltan := [], tmp := "", marcG := [], nomG := "", cuentaV := 0, saliendo := false, micros := [], micV := 0, andando := false, tempo := 0
    static exts := Map("m4a", 1, "mp3", 1, "wma", 1, "flac", 1, "wav", 1, "aac", 1)
    ; un error inesperado no corta la grabación: queda anotado y se sigue
    static Fallo(e, modo) {
        try FileAppend(A_Now "  " this.version "  " Type(e) ": " e.Message " | " e.Extra " | " e.What " L" e.Line "`n", this.dir "\errores.txt", "UTF-8")
        this.pintando := false, this.clips := []            ; que la ventana se pueda volver a dibujar
        try SetTimer(() => this.Refresca(), -50)
        try this.Aviso("Algo falló y quedó anotado: " e.Message)
        return 1
    }
    static Falla(t) {
        throw Error(t)
    }

    ; ── Arranque ───────────────────────────────────────────────────────
    static Start() {
        try DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
        if this.PasaAOtra()
            ExitApp()
        WinSetTitle(this.interno, A_ScriptHwnd), OnMessage(0x4A, ObjBindMethod(this, "MCopia"))
        OnError(ObjBindMethod(this, "Fallo")), this.Lee(), Gfx.Init()
        this.gui := Gui("+Caption +Resize +MinimizeBox +MaximizeBox -DPIScale +0x02000000", Tr(this.nombre))
        this.gui.BackColor := "000000", this.hwnd := this.gui.Hwnd
        dpi := 0
        try dpi := DllCall("GetDpiForWindow", "ptr", this.hwnd, "uint")
        this.dpi := dpi ? dpi : A_ScreenDPI, Gfx.esc := this.dpi / 96 * this.escala / 100
        for par in [[0x0F, "MPinta"], [0x14, "MBorra"], [0x83, "MCalcula"], [0x84, "MZona"], [0x86, "MActivaNC"], [0x24, "MLimites"], [0x46, "MUbica"], [0x47, "MPosCambiada"], [0x85, "MSinMarco"], [0xAE, "MSinMarco"], [0xAF, "MSinMarco"], [0x112, "MSistema"], [0x03, "MMovida"], [0x05, "MTam"], [0x06, "MActiva"]
            , [0x200, "MMueve"], [0x2A3, "MSale"], [0x2A2, "MSale"], [0x201, "MBaja"], [0x203, "MBaja"], [0x202, "MSube"], [0x204, "MDer"], [0x20A, "MRueda"]
            , [0xA0, "MNcMueve"], [0xA1, "MNcBaja"], [0xA2, "MNcSube"], [0xA3, "MNcBaja"], [0x100, "MTecla"], [0x104, "MTecla"], [0x102, "MLetra"]
            , [0x20, "MCursor"], [0x0C, "MSinRepinte"], [0x80, "MSinRepinte"], [0x2E0, "MDpi"], [0x1A, "MCambio"], [0x215, "MSuelta"]]
            OnMessage(par[1], ObjBindMethod(this, par[2]), 3)
        this.Cubre(true)                                     ; antes del primer cálculo y del material
        this.gui.OnEvent("Close", (*) => (this.Cierra(), 1)), this.gui.OnEvent("DropFiles", (g, c, L, *) => this.Trae(L))
        OnExit(ObjBindMethod(this, "Sale"))
        for k in ["busca", "nom"]
            this.eds[k] := Ed()
        Tema.Aplica(this.hwnd), this.Icono()
        if this.fijada
            WinSetAlwaysOnTop(1, this.hwnd)
        for k, m in Map("fCuadro", "Refresca", "fAnima", "Anima", "fAviso", "FinAviso", "fAyuda", "Ayuda", "fTic", "Tic", "fDurs", "MideDurs", "fMira", "Mira", "fCuenta", "Cuenta1")
            this.%k% := ObjBindMethod(this, m)
        this.gui.Show("Hide")
        MonitorGetWorkArea(, &ml, &mt, &mr, &mb), w := Min(this.anchoIni, mr - ml), h := Min(this.altoIni, mb - mt)
        DllCall("SetWindowPos", "ptr", this.hwnd, "ptr", 0, "int", ml + (mr - ml - w) // 2, "int", mt + (mb - mt - h) // 2, "int", w, "int", h, "uint", 0x34)
        try DirCreate(this.dir "\grabando"), DirCreate(this.dir "\temp")
        try FileDelete(this.dir "\temp\*.*")
        this.LeeDatos(), this.Mics(), this.listo := true, this.Relee(), this.Rescata(), this.PonGlobal()
        this.Presenta(this.maxIni), DllCall("SetForegroundWindow", "ptr", this.hwnd)
        SetTimer(ObjBindMethod(this, "Late"), 530), SetTimer(this.fMira, 2500), Actualiza.Ini("GrabadoraModerna")
        if (this.idioma = "")                               ; la primera vez: que elija el idioma
            SetTimer(() => this.EligeIdioma(), -400)
    }
    static idioma := ""
    static EligeIdioma() {
        a := [["Español", () => this.PonIdioma(1)], ["English", () => this.PonIdioma(2)]]
        if (Lengua.Sistema() = "en")                        ; el de Windows va primero, resaltado
            a := [a[2], a[1]]
        this.Pregunta("Idioma · Language", "Elegí el idioma del programa. Lo podés cambiar en Ajustes.`nChoose the language for the app. You can change it in Settings.", a)
    }
    static PonIdioma(i) {
        this.idioma := Lengua.codigos[i], Lengua.Pon(this.idioma), this.GuardaCfg(), WinSetTitle(Tr(this.nombre), this.hwnd), this.Refresca()
    }
    static PuedeCerrar() {
        oc := Grab.est || this.cuentaV || this.trab.Length || this.dlg
        if oc
            this.Aviso(Grab.est || this.cuentaV ? "Primero detené la grabación" : this.dlg ? "Primero respondé la pregunta que está abierta" : "Esperá a que termine de guardarse")
        return !oc
    }
    static CierraYa() => ExitApp()
    ; si ya está abierta, la muestra y esta copia se cierra
    static PasaAOtra() {
        DllCall("CreateMutexW", "ptr", 0, "int", 0, "wstr", "GrabadoraModerna_Unica", "ptr")
        if (A_LastError != 183)
            return false
        h := 0
        loop 50 {
            if (h := DllCall("FindWindowW", "wstr", "AutoHotkey", "wstr", this.interno, "ptr"))
                break
            Sleep(100)
        }
        if h {
            DllCall("GetWindowThreadProcessId", "ptr", h, "uint*", &pid := 0), DllCall("AllowSetForegroundWindow", "uint", pid)
            cd := Buffer(24, 0), NumPut("ptr", 0x47524142, cd), DllCall("SendMessageTimeoutW", "ptr", h, "uint", 0x4A, "ptr", 0, "ptr", cd, "uint", 2, "uint", 5000, "ptr*", 0)
        }
        return true
    }
    static MCopia(w, l, m, h) {
        if (NumGet(l, 0, "ptr") != 0x47524142 || !this.listo)
            return
        SetTimer(() => this.Muestra(), -1), SetTimer(() => Actualiza.AlVolver(), -800)
        return 1
    }
    static Muestra() {
        if DllCall("IsIconic", "ptr", this.hwnd)
            this.Estado(9)
        DllCall("SetForegroundWindow", "ptr", this.hwnd)
    }
    static Icono() {
        try {
            if A_IsCompiled {
                h1 := LoadPicture(A_ScriptFullPath, "Icon1 w32 h32", &t), h2 := LoadPicture(A_ScriptFullPath, "Icon1 w16 h16", &t)
                SendMessage(0x80, 1, h1, , this.hwnd), SendMessage(0x80, 0, h2, , this.hwnd)
            } else if FileExist(A_ScriptDir "\GrabadoraModerna.ico") {
                TraySetIcon(A_ScriptDir "\GrabadoraModerna.ico")
                SendMessage(0x80, 1, LoadPicture(A_ScriptDir "\GrabadoraModerna.ico", "w32 h32", &t), , this.hwnd)
            }
        }
    }
    static Ent(v, d, a, b) => IsInteger(v) ? Max(a, Min(b, Integer(v))) : d
    ; ── Ajustes y datos ────────────────────────────────────────────────
    static props := Map("modo", 1, "calidad", 192, "canales", 2, "cuenta", 0, "limite", 0, "salto", 10, "orden", 1, "vol", 100)
    static llaves := Map("saltea", 0, "global", 0, "fijada", 0, "animV", 1, "autoSel", 1)
    static Lee() {
        f := this.dir "\config.ini", L := (k, d) => IniRead(f, "general", k, d)
        this.idioma := L("idioma", ""), Lengua.Pon(this.idioma = "" ? Lengua.Sistema() : this.idioma)   ; vacío: todavía no lo eligió
        Tema.motor := L("motor", "Automático"), Tema.motor := Tema.motor = "Windows" || Tema.motor = "Fondo de pantalla" ? Tema.motor : "Automático", Tema.material := L("material", "Acrílico"), Tema.modo := L("tema", "Sistema"), Tema.acento := L("acento", "Sistema"), Tema.intens := L("intensidad", "Normal"), Tema.tono := L("tono", "") = "Grafito" ? "Grafito" : "Predeterminado"
        Tema.material := Tema.materiales[this.Ind(Tema.materiales, Tema.material, 3)]
        Tema.LeeVidrio(L)
        if (Tema.acento != "Sistema" && !Tema.colores.Has(Tema.acento))
            Tema.acento := "Sistema"
        Gfx.letra := L("letra", "Nítido"), this.escala := this.Ent(L("interfaz", 100), 100, 90, 125)
        for k, d in this.props
            this.%k% := this.Ent(L(k, d), d, 0, 9999)
        for k, d in this.llaves
            this.%k% := L(k, d) = 1
        this.modo := Max(1, Min(3, this.modo)), this.canales := this.canales = 1 ? 1 : 2, this.orden := Max(1, Min(4, this.orden)), this.vol := Min(100, this.vol), this.salto := Max(1, this.salto)
        this.calidad := this.cals[this.Ind(this.cals, this.calidad, 3)], this.fmt := this.fmts[this.Ind(this.fmts, L("formato", "m4a"))]
        this.mic := L("microfono", ""), this.carpeta := L("carpeta", ""), this.carpeta := this.carpeta = "" ? this.CarpBase() : this.carpeta
        this.anchoIni := this.Ent(L("ancho", ""), Round(980 * A_ScreenDPI / 96), 480, 9999), this.altoIni := this.Ent(L("alto", ""), Round(640 * A_ScreenDPI / 96), 400, 9999), this.maxIni := L("maximizada", 0) = 1
        Grab.saltea := this.saltea, Repro.vol := this.vol / 100
    }
    static CarpBase() {                                     ; la que ya exista; si no hay ninguna, según el idioma
        es := A_MyDocuments "\Grabaciones de sonido", en := A_MyDocuments "\Sound recordings"
        return InStr(FileExist(es), "D") ? es : InStr(FileExist(en), "D") ? en : Lengua.lang = "en" ? en : es
    }
    static GuardaCfg() {
        f := this.dir "\config.ini", DirCreate(this.dir)
        if !FileExist(f)
            FileAppend("", f, "UTF-16")
        d := Map("motor", Tema.motor, "material", Tema.material, "tema", Tema.modo, "acento", Tema.acento, "intensidad", Tema.intens, "tono", Tema.tono, "letra", Gfx.letra, "interfaz", this.escala, "formato", this.fmt, "microfono", this.mic
            , "carpeta", this.carpeta = this.CarpBase() ? "" : this.carpeta, "maximizada", this.maxi ? 1 : 0, "idioma", this.idioma)
        for k in this.props
            d[k] := this.%k%
        for k in this.llaves
            d[k] := this.%k% ? 1 : 0
        if (!this.maxi && !WinGetMinMax(this.hwnd)) {
            WinGetPos(, , &w, &h, this.hwnd)
            d["ancho"] := w, d["alto"] := h
        }
        Tema.GuardaVidrio(d)
        for k, v in d
            IniWrite(v, f, "general", k)
    }
    ; duraciones ya medidas y marcas de cada grabación
    static LeeDatos() {
        try loop parse FileRead(this.dir "\datos.txt", "UTF-8"), "`n", "`r" {
            q := StrSplit(A_LoopField, "`t")
            if (q.Length < 4)
                continue
            if IsNumber(q[3])
                this.durs[q[1]] := [q[2], Number(q[3])]
            m := []
            for v in StrSplit(q[4], ",")
                if IsNumber(v)
                    m.Push(Number(v))
            if m.Length
                this.marcas[q[1]] := m
        }
    }
    static GuardaDatos() {
        s := "", ks := Map()
        for k in this.durs
            ks[k] := 1
        for k in this.marcas
            ks[k] := 1
        for k in ks {
            if (!this.durs.Has(k) && !this.marcas.Has(k) || !FileExist(k) && DirExist(RegExReplace(k, "\\[^\\]*$")))
                continue                                    ; ya no está
            d := this.durs.Get(k, ["", ""]), s .= k "`t" d[1] "`t" d[2] "`t"
            for v in this.marcas.Get(k, [])
                s .= (A_Index = 1 ? "" : ",") Round(v, 3)
            s .= "`n"
        }
        this.Segura(this.dir "\datos.txt", s)
    }
    static Segura(ruta, t) {                                ; escribe aparte y recién después reemplaza
        try {
            f := FileOpen(ruta ".tmp", "w", "UTF-8"), f.Write(t), f.Close(), FileMove(ruta ".tmp", ruta, 1)
        }
    }
    static Cubre(si) {                                       ; DWMWA_CLOAK
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", this.hwnd, "uint", 13, "int*", si ? 1 : 0, "uint", 4)
    }
    static Sale(motivo, *) {
        if !this.listo
            return
        this.Cubre(true)                                     ; desaparece en el acto, sin pasar por blanco
        ; si algo se traba al cerrar, a los 8 segundos Windows termina el programa igual
        DllCall("CreateTimerQueueTimer", "ptr*", &x := 0, "ptr", 0, "ptr", DllCall("GetProcAddress", "ptr", DllCall("GetModuleHandleW", "wstr", "kernel32", "ptr"), "astr", "TerminateProcess", "ptr"), "ptr", -1, "uint", 8000, "uint", 0, "uint", 8)
        try Grab.Termina()                                  ; se apaga la PC: lo grabado queda en el disco y se recupera al volver a abrir
        try this.GuardaCfg()
        try this.GuardaDatos()
        this.Muere()
    }
    static Muere() {
        this.Cubre(true), DllCall("ShowWindow", "ptr", this.hwnd, "int", 0)
        try DllCall("ole32\OleFlushClipboard")
        DllCall("TerminateProcess", "ptr", -1, "uint", 0)
    }
    static Cierra(*) {
        if this.dlg
            return this.Refresca()
        if (Grab.est || this.cuentaV) {
            this.Muestra()
            if this.cuentaV
                return (this.CortaCuenta(), this.Cierra())
            return this.Pregunta("Estás grabando", "¿Guardamos lo que grabaste hasta ahora y cerramos?", [["Guardar y cerrar", () => (this.saliendo := true, this.Detiene())], ["Seguir grabando", 0]])
        }
        if this.trab.Length {                               ; falta terminar de guardar
            this.saliendo := true, this.Marcha(), this.Refresca()
            return
        }
        ExitApp()
    }

    ; ── Grabar ─────────────────────────────────────────────────────────
    static modosG := ["Micrófono", "Sonido de la PC", "Micrófono y sonido de la PC"], fmts := ["m4a", "mp3", "wma", "flac", "wav"], cals := [96, 128, 192, 320]
    static Mics() => this.micros := Grab.Lista()
    static NomMic() {
        for q in this.micros
            if (q[1] = this.mic)
                return q[2]
        return "Predeterminado de Windows"
    }
    static Alterna(*) {                                     ; botón rojo, Ctrl+R y el atajo global
        if this.dlg
            return
        this.pop := 0, this.vista := "edit"
        if this.cuentaV
            this.CortaCuenta()
        else if Grab.est
            this.Detiene()
        else if this.cuenta
            this.Calla(), this.cuentaV := this.cuenta, SetTimer(this.fCuenta, 1000)
        else
            this.Empieza()
        this.Refresca()
    }
    static Cuenta1() {
        if (--this.cuentaV <= 0)
            this.CortaCuenta(), this.Empieza()
        this.Refresca()
    }
    static CortaCuenta() => (this.cuentaV := 0, SetTimer(this.fCuenta, 0))
    static Empieza() {
        Critical
        if (Grab.est || this.saliendo)
            return
        this.CierraRec(), this.Suelta(), this.foco := "", this.nomG := this.Libre(this.carpeta, Tr("Grabación")), this.marcG := []
        this.tmp := this.dir "\grabando\" A_Now "_" A_MSec ".wav"
        try {
            DirCreate(this.dir "\grabando")
            Grab.Empieza(this.tmp, this.modo, this.mic, this.canales)
        } catch as e {
            try FileDelete(this.tmp)
            this.tmp := "", this.ErrorMic(e)
            return
        }
        this.Marcha(), this.Refresca()
    }
    static ErrorMic(e) {
        n := e.HasOwnProp("Number") ? e.Number & 0xFFFFFFFF : 0
        if (n = 0x80070005)
            this.Pregunta("Windows no deja usar el micrófono", "El permiso está apagado. En Configuración activá «Acceso al micrófono» y «Permitir que las aplicaciones de escritorio accedan al micrófono».", [["Abrir Configuración", () => this.Abre("ms-settings:privacy-microphone")], ["Cerrar", 0]])
        else if (n = 0x80070490 || this.modo != 2 && !this.Mics().Length)
            this.Mensaje("No hay micrófono", this.modo = 2 ? "Windows no encontró parlantes ni auriculares para escuchar lo que suena en la PC." : "Conectá un micrófono, o elegí «Sonido de la PC» para grabar lo que se escucha en los parlantes.")
        else if (n = 0x8889000A)
            this.Mensaje("El micrófono está ocupado", "Otro programa lo está usando solo para él. Cerralo y volvé a probar.")
        else
            this.Mensaje("No se pudo empezar a grabar", e.Message)
    }
    static PausaG(*) {
        Critical
        try (Grab.est = 1) ? Grab.Pausa() : Grab.Sigue()
        catch as e                                          ; sigue en pausa: no se pierde nada
            this.ErrorMic(e)
        this.Marcha(), this.Refresca()
    }
    static Detiene(porque := "", *) {
        Critical
        if !Grab.est
            return
        s := Grab.Termina(), t := this.tmp, this.tmp := ""
        if (s < 0.2) {
            try FileDelete(t)
            try FileDelete(t ".txt")
            this.Aviso(porque = "" ? "Fue muy corta: no se guardó nada" : porque)
            if this.saliendo
                SetTimer(() => this.Cierra(), -1)
        } else {
            this.Encola(t, this.nomG, this.marcG)
            if (porque != "")
                this.Aviso(porque)
        }
        this.Marcha(), this.Refresca()
    }
    static Descarta(*) {
        ant := Grab.est
        if (ant = 1)
            this.PausaG()
        this.Pregunta("¿Descartar la grabación?", "Se pierden los " this.T(Grab.Seg) " que grabaste. No se puede recuperar.", [["Descartar", () => this.Tira()], ["Seguir grabando", () => ant = 1 ? this.PausaG() : 0]])
    }
    static Tira() {
        Critical
        Grab.Termina()
        try FileDelete(this.tmp)
        try FileDelete(this.tmp ".txt")
        this.tmp := "", this.Refresca()
    }
    static Encola(tmp, nom, marcas) {
        w := Wav(tmp), this.trab.Push({src: w, tramos: [[0, w.n]], fmt: this.fmt, kb: this.calidad, nom: nom, dir: this.carpeta, marcas: marcas, tmp: tmp, c: 0, cambia: "", dst: "", nueva: true}), this.Marcha()
    }
    ; grabaciones que quedaron a medias (se cortó la luz, se cerró Windows)
    static Rescata() {
        n := 0
        loop files this.dir "\grabando\*.wav" {
            r := A_LoopFileFullPath
            try {
                w := Wav(r), l := w.Dur, w.Cierra()
                if (l < 0.2)
                    App.Falla("vacía")
                m := []
                try for v in StrSplit(FileRead(r ".txt"), ",")
                    if IsNumber(v)
                        m.Push(Number(v))
                this.Encola(r, Tr("Grabación recuperada"), m), n++
            } catch {
                try FileDelete(r)
            }
        }
        if n
            this.Aviso(n = 1 ? "Había una grabación sin terminar: se está recuperando" : "Había " n " grabaciones sin terminar: se están recuperando")
    }
    static Marca(*) {                                       ; marca un momento, grabando o escuchando
        if Grab.est {
            this.marcG.Push(Round(Grab.Seg, 3)), s := ""
            for v in this.marcG
                s .= v ","
            this.Segura(this.tmp ".txt", s), this.Aviso("Marca " this.marcG.Length " en " this.T(this.marcG[-1]))
        } else if this.w {
            x := Round(Repro.pos / this.w.sr, 3), L := this.marcas.Get(this.sel, []), i := 1
            while (i <= L.Length && L[i] < x - 0.05)
                i++
            if (i <= L.Length && Abs(L[i] - x) <= 0.05)
                L.RemoveAt(i), this.Aviso("Marca quitada")
            else
                L.InsertAt(i, x), this.Aviso("Marca en " this.T(x))
            this.PonMarcas(this.sel, L)
        }
        this.Refresca()
    }
    static PonMarcas(r, L) {
        if L.Length
            this.marcas[r] := L
        else if this.marcas.Has(r)
            this.marcas.Delete(r)
        this.GuardaDatos()
    }
    static SacaMarca(i) => () => (L := this.marcas[this.sel], L.RemoveAt(i), this.PonMarcas(this.sel, L), this.Refresca())
    static AMarca(d, *) {                                   ; salta a la marca anterior o a la siguiente
        if !this.w
            return
        x := Repro.pos / this.w.sr, L := this.marcas.Get(this.sel, []), r := d < 0 ? 0 : -1
        for v in L
            if (d < 0 && v < x - (Repro.va ? 1 : 0.05))
                r := v
            else if (d > 0 && v > x + 0.05) {
                r := v
                break
            }
        if (r >= 0)
            this.IrA(r * this.w.sr)
    }

    ; ── El motor: graba, reproduce y guarda ────────────────────────────
    static Marcha() {
        if !this.andando
            this.andando := true, SetTimer(this.fTic, 25)
    }
    static Tic() {
        Critical
        algo := false
        if (Grab.est = 1) {
            algo := true
            try Grab.Toma()
            catch as e
                this.Detiene((e.HasOwnProp("Number") && (e.Number & 0xFFFFFFFF) = 0x88890004 ? "Se desconectó el micrófono" : "Se cortó la grabación: " e.Message) ". Lo grabado se guardó")
            if (this.limite && Grab.est && Grab.Seg >= this.limite * 60)
                this.Detiene("Llegó al límite de " this.limite " minutos y se guardó")
            if (Grab.est = 1 && (n := Grab.picos.Length) != this.uPic)     ; solo cuando hay una barra nueva
                this.uPic := n, this.RefrescaIds("vivo", n & 1 ? "tiempo" : "")
            else if (Grab.saltea && Grab.calla > 30 && !Mod(Grab.calla, 10))
                this.RefrescaIds("tiempo")
        } else if Grab.prueba {
            algo := true
            try Grab.PruebaMide(), this.RefrescaIds("nivel")
            catch
                Grab.PruebaFin(), this.Refresca()
        }
        if Repro.va {
            algo := true
            try fin := Repro.Tic()
            catch as e
                Repro.Pausa(), fin := true, this.Aviso(e.Message)
            if fin
                this.Refresca()
            else
                this.Sigue1(), this.Cursor()
        }
        if this.dec {
            algo := true
            try {
                if this.dec.Paso(18)
                    this.dec := 0, this.Lista1(this.prev)
                else
                    this.RefrescaIds("onda")
            } catch as e
                this.dec := 0, this.malo := this.Claro(e), this.Refresca()
        }
        if this.trab.Length
            algo := true, this.Trabaja()
        if (!algo && Grab.est != 1)
            this.andando := false, SetTimer(this.fTic, 0)
    }
    static uPic := -1, uCur := "", uTxt := ""
    static Cursor() {                                       ; mientras suena redibuja solo la franja por donde pasa la línea
        if (this.vista != "edit" || !this.rects.Has("onda"))
            return
        r := this.rects["onda"], x := Round(this.XDe(Repro.pos) * Gfx.esc), k := this.v0 "|" this.v1 "|" this.ow
        if (this.uCur is Array && this.uCur[2] = k) {
            a := this.uCur[1]
            if (a != x)
                this.rects["cur"] := [Min(a, x) / Gfx.esc - 4, r[2] + 1, Abs(a - x) / Gfx.esc + 8, r[4] - 26], this.RefrescaIds("cur")
        } else
            this.RefrescaIds("onda")
        this.uCur := [x, k], s := this.T(Repro.pos / this.w.sr)
        if (s != this.uTxt)
            this.uTxt := s, this.RefrescaIds("tiempo")
    }
    ; un pedacito del guardado que esté pendiente
    static Trabaja() {
        j := this.trab[1]
        try {
            if !j.c {
                j.dst := this.dir "\temp\sale" A_TickCount "." j.fmt, j.c := Codif(j.src, j.tramos, j.dst, j.fmt, j.kb)
                return
            }
            if !j.c.Paso(18)
                return this.RefrescaIds("guarda")
            esp := j.c.tot / j.src.sr, j.c := 0
            if (j.fmt != "wav" && ((d := MF.Dur(j.dst)) < esp * 0.9 - 0.4 || !FileGetSize(j.dst)))
                this.Falla("el archivo salió incompleto")
        } catch as e {
            if j.c
                try j.c.Corta()
            j.c := 0
            try FileDelete(j.dst)
            if (j.fmt != "wav") {                           ; nada se pierde: si Windows no puede con ese formato, queda en WAV
                try FileAppend(A_Now "  " this.version "  formato " j.fmt ": " e.Message " L" e.Line "`n", this.dir "\errores.txt", "UTF-8")
                j.porque := "Windows no pudo guardar en " StrUpper(j.fmt) ": quedó en WAV", j.fmt := "wav"
                return
            }
            this.trab.RemoveAt(1), j.src := 0, this.saliendo := false
            return this.Mensaje("No se pudo guardar", e.Message (j.tmp = "" ? "" : "`n`nLo grabado no se perdió: se va a volver a intentar la próxima vez que abras el programa."))
        }
        try this.Entrega(j)
        catch as e {
            try FileDelete(j.dst)
            this.saliendo := false, this.Mensaje("No se pudo guardar en la carpeta", e.Message "`n" j.dir (j.tmp = "" ? "" : "`n`nLo grabado no se perdió: elegí otra carpeta en Ajustes y volvé a abrir el programa."))
        }
        this.trab.RemoveAt(1), this.Refresca()
        if (this.saliendo && !this.trab.Length)
            SetTimer(() => this.Cierra(), -1)
    }
    static Entrega(j) {
        if (j.cambia != "") {                               ; reemplaza a la original, que va a la Papelera
            if (this.sel = j.cambia)
                this.Suelta()
            j.src.Cierra(), r := RegExReplace(j.cambia, "\.[^.\\]*$") "." j.fmt
            if FileExist(j.cambia)
                try FileRecycle(j.cambia)
            if FileExist(j.cambia)                          ; sin Papelera (un pendrive, la red): no la borra, le cambia el nombre
                FileMove(j.cambia, j.dir "\" this.Libre(j.dir, j.nom Tr(" (original)")) RegExReplace(j.cambia, "^.*(?=\.)"))
            this.durs.Has(j.cambia) ? this.durs.Delete(j.cambia) : 0, this.marcas.Has(j.cambia) ? this.marcas.Delete(j.cambia) : 0
        } else if j.HasOwnProp("ruta")
            r := RegExReplace(j.ruta, "\.[^.\\]*$") "." j.fmt
        else {
            DirCreate(j.dir)
            r := j.dir "\" this.Libre(j.dir, j.nom, j) "." j.fmt
        }
        FileMove(j.dst, r, 1)
        if j.marcas.Length
            this.marcas[r] := j.marcas
        else if this.marcas.Has(r)
            this.marcas.Delete(r)
        j.src := 0
        if (j.tmp != "") {
            try FileDelete(j.tmp)
            try FileDelete(j.tmp ".txt")
        }
        this.Relee(), this.GuardaDatos()
        if j.HasOwnProp("porque")
            this.Aviso(j.porque)
        else if j.HasOwnProp("ruta")
            this.Aviso("Exportado: " RegExReplace(r, "^.*\\"))
        if (!Grab.est && !this.saliendo && !j.HasOwnProp("ruta") && (this.autoSel || !j.nueva) && !Repro.va)
            this.Elige(r)
    }

    ; ── Lista de grabaciones ───────────────────────────────────────────
    static Libre(dir, base, yo := 0) {                            ; primer nombre sin usar, sea cual sea el formato
        base := this.Limpio(base), n := base, i := 1
        while this.Usado(dir, n, yo)
            n := base " (" (++i) ")"
        return n
    }
    static Usado(dir, n, yo := 0) {
        loop files dir "\" n ".*"
            if this.exts.Has(StrLower(A_LoopFileExt))
                return true
        for j in this.trab
            if (j != yo && j.dir = dir && j.nom = n && j.nueva)
                return true
        return false
    }
    static Limpio(s) => (s := RTrim(Trim(RegExReplace(s, "[\\/:*?`"<>|\x00-\x1F]", " ")), ". "), s = "" ? "Grabación" : SubStr(s, 1, 120))
    static Relee() {
        L := [], s := "", this.faltan := []
        try loop files this.carpeta "\*.*" {
            e := StrLower(A_LoopFileExt)
            if (!this.exts.Has(e) || InStr(A_LoopFileAttrib, "H"))
                continue
            o := {ruta: A_LoopFileFullPath, nom: SubStr(A_LoopFileName, 1, -StrLen(e) - 1), ext: e, peso: A_LoopFileSize, fecha: A_LoopFileTimeModified, dur: ""}
            k := o.peso "|" o.fecha, s .= A_LoopFileName "|" k "`n"
            if (this.durs.Has(o.ruta) && this.durs[o.ruta][1] = k)
                o.dur := this.durs[o.ruta][2]
            else
                this.faltan.Push(o)
            L.Push(o)
        }
        this.firma := s, this.items := L, this.Filtra()
        if this.faltan.Length
            SetTimer(this.fDurs, -30)
        if (this.sel != "" && !FileExist(this.sel))
            this.Suelta()
        this.Refresca()
    }
    static Mira() {                                         ; ¿cambió algo en la carpeta? ¿se enchufó un micrófono?
        if (!this.activa || Grab.est || this.trab.Length)
            return
        s := ""
        try loop files this.carpeta "\*.*"
            if (this.exts.Has(StrLower(A_LoopFileExt)) && !InStr(A_LoopFileAttrib, "H"))
                s .= A_LoopFileName "|" A_LoopFileSize "|" A_LoopFileTimeModified "`n"
        if (s != this.firma)
            this.Relee()
        if (this.sel = "" && this.vista = "edit") {
            n := this.micros.Length, v := this.micV, this.Mics(), this.micV := Grab.Vol(this.mic)
            if (n != this.micros.Length || (v is Array) != (this.micV is Array) || v is Array && (v[1] != this.micV[1] || v[2] != this.micV[2]) && !this.arrastre)
                this.Refresca()
        }
    }
    static MideDurs() {
        if Grab.est {
            SetTimer(this.fDurs, -2000)
            return
        }
        t0 := A_TickCount
        while (this.faltan.Length && A_TickCount - t0 < 40) {
            o := this.faltan.RemoveAt(1), d := -1
            try w := Wav(o.ruta), d := w.Dur, w.Cierra(), w := 0
            catch
                d := MF.Dur(o.ruta)
            o.dur := d, this.durs[o.ruta] := [o.peso "|" o.fecha, Round(d, 3)]
        }
        if this.faltan.Length
            SetTimer(this.fDurs, -20)
        this.Refresca()
    }
    static Filtra() {
        b := this.eds.Has("busca") ? Trim(this.eds["busca"].t) : "", s := ""
        for o in this.items
            if (b = "" || InStr(o.nom, b))
                s .= (this.orden <= 2 ? o.fecha : this.orden = 3 ? StrLower(o.nom) : Format("{:012}", Round(Max(0, o.dur = "" ? 0 : o.dur) * 1000))) "`t" A_Index "`n"
        L := []
        if (s != "")
            loop parse Sort(RTrim(s, "`n"), this.orden = 1 || this.orden = 4 ? "R" : "", this.orden = 3 ? (a, b, *) => StrCompare(StrSplit(a, "`t")[1], StrSplit(b, "`t")[1], "Logical") : unset), "`n"
                L.Push(this.items[Integer(StrSplit(A_LoopField, "`t")[2])])
        this.vistos := L
    }
    static Item() {
        for o in this.items
            if (o.ruta = this.sel)
                return o
        return 0
    }
    static Trae(L) {                                        ; archivos soltados sobre la ventana: los copia a la carpeta
        n := 0, u := ""
        for r in L {
            SplitPath(r, , , &e, &nom)
            if (!this.exts.Has(StrLower(e)) || DirExist(r))
                continue
            try DirCreate(this.carpeta), u := this.carpeta "\" this.Libre(this.carpeta, nom) "." e, FileCopy(r, u), n++
        }
        this.Relee(), this.Aviso(n ? (n = 1 ? "Se copió 1 archivo" : "Se copiaron " n " archivos") " a tu carpeta" : "Solo se pueden traer audios M4A, MP3, WMA, FLAC, WAV o AAC")
        if (n = 1 && !Grab.est)
            this.Elige(u)
    }

    ; ── Escuchar ───────────────────────────────────────────────────────
    static Suelta() {                                       ; deja libre el archivo abierto
        Critical
        Grab.PruebaFin(), Repro.Cierra(), this.rec := 0, this.malo := "", this.autoT := false, this.barC := "", this.sel := ""
        if this.dec
            this.dec.Corta(), this.dec := 0
        if this.w {
            usado := false
            for j in this.trab
                usado := usado || j.src = this.w
            if !usado
                this.w.Cierra()
            this.w := 0
        }
        if (this.prev != "")
            try FileDelete(this.prev)
        this.prev := ""
    }
    static Elige(ruta, tocar := false, *) {
        Critical
        if (Grab.est || this.cuentaV)
            return this.Aviso("Primero detené la grabación")
        this.vista := "edit"
        if (this.sel = ruta && (this.w || this.dec)) {
            if (tocar && this.w && !Repro.va)
                this.Toca()
            return this.Refresca()
        }
        this.Suelta(), this.sel := ruta, this.autoT := tocar
        try {
            if (SubStr(ruta, -4) != ".wav")
                this.Falla("formato")
            this.w := Wav(ruta), this.Abierta()
        } catch {
            this.w := 0, this.prev := this.dir "\temp\ver" A_TickCount Random(100, 999) ".wav"
            try this.dec := Decod(ruta, this.prev), this.Marcha()
            catch as e
                this.dec := 0, this.malo := this.Claro(e)
        }
        this.VeItem(), this.Refresca()
    }
    static Claro(e) => InStr(e.Message, "0x") ? "Está dañada, o tu Windows no reconoce ese tipo de audio " RegExReplace(e.Message, "s).*?(\(0x\w+\)).*", "$1") : e.Message
    static Lista1(r) {
        try this.w := Wav(r), this.Abierta()
        catch as e
            this.malo := this.Claro(e)
        this.Refresca()
    }
    static Abierta() {
        this.v0 := 0, this.v1 := this.w.n, Repro.Pone(this.w), Repro.vel := 1.0
        if this.autoT
            this.autoT := false, this.Toca()
    }
    static VeItem() {                                       ; que la elegida quede a la vista en la lista
        for o in this.vistos
            if (o.ruta = this.sel) {
                y := (A_Index - 1) * 60, s := this.scr.Get("lista", 0), h := this.lim.Has("lista") ? this.lim["lista"].h : 300
                this.scr["lista"] := y < s ? y : y + 64 > s + h ? y + 64 - h : s
            }
    }
    static Mueve(d) {
        i := 0
        for o in this.vistos
            if (o.ruta = this.sel)
                i := A_Index
        if this.vistos.Length
            this.Elige(this.vistos[Max(1, Min(this.vistos.Length, i + d))].ruta)
    }
    static Toca(*) {
        Critical
        if !this.w
            return
        try (Repro.va) ? Repro.Pausa() : Repro.Va1()
        catch as e
            this.Aviso(e.Message)
        this.Marcha(), this.Refresca()
    }
    static Calla() => Repro.Pausa()
    static IrA(f, *) {
        Critical
        if !this.w
            return
        try Repro.Ir(f)
        this.Sigue1(true), this.Refresca()
    }
    static Salta(d, *) => this.w ? this.IrA(Repro.pos + d * this.salto * this.w.sr) : 0
    static Sigue1(ya := false) {                            ; con acercamiento, la vista acompaña a lo que suena
        a := this.v1 - this.v0, p := Repro.pos
        if (a < this.w.n && !this.arrastre && (p < this.v0 || p > this.v1))
            this.PonVista(ya ? p - a / 2 : p, a)
    }
    static PonVista(a, l) {
        n := this.w.n, l := Max(Min(n, this.w.sr // 2), Min(n, l)), a := Max(0, Min(n - l, a)), this.v0 := a, this.v1 := a + l
    }
    static Zoom(f, x := -1, *) {
        if !this.w
            return
        a := this.v1 - this.v0, l := Max(Min(this.w.n, this.w.sr // 2), Min(this.w.n, a / f)), c := x >= 0 ? x : (Repro.pos >= this.v0 && Repro.pos <= this.v1 ? Repro.pos : this.v0 + a / 2)
        this.PonVista(c - (c - this.v0) * l / a, l), this.Refresca()
    }
    static vels := [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 2.5, 3]
    static VelT(v) => StrReplace(RegExReplace(Round(v, 2), "\.?0+$"), ".", ",") "x"
    static MenuVel(x, y) {
        L := []
        for v in this.vels
            L.Push(this.I(this.VelT(v), v = 1 ? "Normal" : "", this.VelFn(v), Repro.vel = v))
        this.Menu("vel", x, y - 6, L, 150, 0, true)
    }
    static VelFn(v) => () => this.PonVel(v)
    static PonVel(v) {
        Critical
        try Repro.PonVel(v)
    }
    static PonVol(f) => (Repro.PonVol(f), this.vol := Round(f * 100))

    ; ── Recortar ───────────────────────────────────────────────────────
    static Recorta(*) {
        if this.rec
            return this.CierraRec()
        if (!this.w || this.w.Dur < 0.3)
            return
        this.Calla(), this.rec := {a: this.v0 + (this.v1 - this.v0) * 0.15, b: this.v0 + (this.v1 - this.v0) * 0.85}, this.Tope(), this.Refresca()
    }
    static CierraRec(*) {
        if this.rec
            this.rec := 0, Repro.desde := 0, Repro.hasta := this.w ? this.w.n : 0
        this.Refresca()
    }
    static Tope() {
        m := this.w.sr // 10, r := this.rec, r.a := Integer(Max(0, Min(this.w.n - m, r.a))), r.b := Integer(Max(r.a + m, Min(this.w.n, r.b)))
        Repro.desde := r.a, Repro.hasta := r.b
        if (!Repro.va && (Repro.pos < r.a || Repro.pos > r.b))
            Repro.pos := r.a
    }
    static Corta(quita, *) {
        r := this.rec, w := this.w, L := !quita ? [[r.a, r.b]] : []
        if quita {
            if (r.a > 0)
                L.Push([0, r.a])
            if (r.b < w.n)
                L.Push([r.b, w.n])
        }
        t := 0
        for q in L
            t += q[2] - q[1]
        if (t < w.sr // 10)
            return this.Aviso("No quedaría nada")
        this.Pregunta(quita ? "Quitar la parte marcada" : "Conservar solo la parte marcada", "La grabación queda en " this.T(t / w.sr) ". Si reemplazás la original, la anterior va a la Papelera de reciclaje."
            , [["Guardar una copia", () => this.CortaYa(L, false)], ["Reemplazar", () => this.CortaYa(L, true)], ["Cancelar", 0]])
    }
    static CortaYa(L, cambia) {
        o := this.Item(), m := [], sr := this.w.sr
        if !o
            return
        for v in this.marcas.Get(this.sel, []) {            ; las marcas se corren junto con el sonido
            ac := 0
            for q in L {
                if (v * sr >= q[1] && v * sr <= q[2])
                    m.Push(Round((ac + v * sr - q[1]) / sr, 3))
                ac += q[2] - q[1]
            }
        }
        f := this.FmtDe(o.ext), d := RegExReplace(o.ruta, "\\[^\\]*$")
        this.trab.Push({src: this.w, tramos: L, fmt: f, kb: this.calidad, nom: cambia ? o.nom : this.Libre(d, o.nom Tr(" (recorte)")), dir: d, marcas: m, tmp: "", c: 0, cambia: cambia ? o.ruta : "", dst: "", nueva: !cambia})
        this.CierraRec(), this.Marcha()
    }
    static FmtDe(e) => this.Ind(this.fmts, e, 0) ? e : "m4a"

    ; ── Archivo ────────────────────────────────────────────────────────
    static Pregunta(tit, txt, bot, campo := "", campos := 0) {
        this.vista := "edit"
        this.pop := 0, this.dlg := {tit: tit, txt: txt, bot: bot, campo: campo, campos: campos ? campos : campo = "" ? [] : [[campo, ""]], cur: 1}, this.foco := campo, this.parpadeo := true, this.Refresca()
    }
    static Renombra(*) {
        if !(o := this.Item())
            return
        e := this.eds["nom"], e.t := o.nom, e.a := 0, e.c := StrLen(o.nom), e.undo := []
        this.Pregunta("Cambiar el nombre", "", [["Guardar", () => this.Renombra1(o)], ["Cancelar", 0]], "nom")
    }
    static Renombra1(o) {
        Critical
        n := this.Limpio(this.eds["nom"].t), d := RegExReplace(o.ruta, "\\[^\\]*$"), r := d "\" n "." o.ext
        if (n == o.nom)
            return
        if (r != o.ruta && FileExist(r))
            return this.Aviso("Ya hay una grabación con ese nombre")
        for j in this.trab
            if (j.cambia = o.ruta)
                return this.Aviso("Esperá a que termine de guardarse")
        p := Repro.pos, this.Suelta()
        try {
            FileMove(o.ruta, r)
            for m in [this.durs, this.marcas]
                if m.Has(o.ruta)
                    v := m.Delete(o.ruta), m[r] := v
        } catch
            r := o.ruta, this.Aviso("No se pudo cambiar el nombre. Puede estar abierta en otro programa")
        this.Relee(), this.GuardaDatos(), this.Elige(r)
        if this.w
            Repro.Ir(p)
    }
    static Borra(*) {
        if (o := this.Item())
            this.Pregunta("¿Borrar «" o.nom "»?", "Va a la Papelera de reciclaje. Desde ahí la podés recuperar.", [["Borrar", () => this.Borra1(o)], ["Cancelar", 0]])
    }
    static Borra1(o) {
        Critical
        i := 1
        for q in this.vistos
            if (q.ruta = o.ruta)
                i := A_Index
        this.Suelta()
        try FileRecycle(o.ruta)
        if FileExist(o.ruta)
            this.Aviso("No se pudo borrar. Puede estar abierta en otro programa")
        this.Relee()
        if this.vistos.Length
            this.Elige(this.vistos[Min(i, this.vistos.Length)].ruta)
    }
    static VeCarpeta(*) {
        try {
            DirCreate(this.carpeta), Run(this.sel != "" && FileExist(this.sel) ? 'explorer.exe /select,"' this.sel '"' : 'explorer.exe "' this.carpeta '"')
        } catch
            this.Aviso("No se pudo abrir la carpeta")
    }
    static Abre(q) {
        try Run(q)
        catch
            this.Aviso("Windows no lo pudo abrir")
    }
    static CopiaArch(*) {                                   ; copia el archivo: se pega en WhatsApp, un correo o una carpeta
        if (this.sel = "")
            return
        n := StrLen(this.sel) * 2 + 4, g := DllCall("GlobalAlloc", "uint", 0x42, "uptr", 20 + n, "ptr"), p := DllCall("GlobalLock", "ptr", g, "ptr")
        NumPut("uint", 20, p), NumPut("uint", 1, p, 16), StrPut(this.sel, p + 20, "UTF-16"), DllCall("GlobalUnlock", "ptr", g), ok := 0
        if DllCall("OpenClipboard", "ptr", this.hwnd)
            DllCall("EmptyClipboard"), ok := DllCall("SetClipboardData", "uint", 15, "ptr", g, "ptr"), DllCall("CloseClipboard")
        if !ok
            DllCall("GlobalFree", "ptr", g)
        this.Aviso(ok ? "Copiada: pegala con Ctrl+V en un chat, un correo o una carpeta" : "No se pudo copiar")
    }
    static MenuExp(x, y) {
        L := []
        for f in this.fmts
            L.Push(this.I(this.FmtT(f), "", this.ExpFn(f)))
        this.Menu("exp", x, y, L, 250)
    }
    static FmtT(f) => Map("m4a", "M4A (AAC), liviano y compatible", "mp3", "MP3, para cualquier aparato", "wma", "WMA, de Windows", "flac", "FLAC, sin pérdida", "wav", "WAV, sin comprimir")[f]
    static ExpFn(f) => () => this.Exporta(f)
    static Exporta(f) {
        if (!this.w || !(o := this.Item()))
            return
        w := this.w, m := this.marcas.Get(this.sel, []).Clone(), this.gui.Opt("+OwnDialogs")
        r := FileSelect("S16", this.carpeta "\" o.nom "." f, Tr("Exportar en " StrUpper(f)), StrUpper(f) " (*." f ")")
        if (r = "")
            return
        if (SubStr(r, -StrLen(f) - 1) != "." f)
            r .= "." f
        if (r = o.ruta || !w.vis)
            return this.Aviso("Elegí otro nombre: esa es la grabación original")
        this.trab.Push({src: w, tramos: [[0, w.n]], fmt: f, kb: this.calidad, nom: o.nom, dir: RegExReplace(r, "\\[^\\]*$"), marcas: m, tmp: "", c: 0, cambia: "", dst: "", nueva: false, ruta: r}), this.Marcha()
    }
    static MenuItem(x, y) {
        I := ObjBindMethod(this, "I"), si := this.w != 0
        this.Menu("item", x, y, [I(Repro.va ? "Pausar" : "Reproducir", "Espacio", () => this.Toca(), 0, si), I("Recortar", "Ctrl+T", () => this.Recorta(), this.rec != 0, si), I("Poner una marca acá", "M", () => this.Marca(), 0, si), "-"
            , I("Cambiar el nombre…", "F2", () => this.Renombra()), I("Copiar el archivo", "Ctrl+C", () => this.CopiaArch()), I("Exportar en otro formato", "›", () => this.MenuExp(x, y), 0, si), I("Mostrar en la carpeta", "", () => this.VeCarpeta()), "-"
            , I("Borrar", "Supr", () => this.Borra())])
    }
    static ItemMenu(r) => (*) => (this.Elige(r), this.sel = r ? this.MenuItem(this.mx, this.my) : 0)
    static MenuOrd(x, y) {
        L := []
        for t in ["Más nuevas primero", "Más viejas primero", "Por nombre", "Más largas primero"]
            L.Push(this.I(t, "", this.OrdFn(A_Index), this.orden = A_Index))
        this.Menu("ord", x, y, L)
    }
    static OrdFn(i) => () => (this.orden := i, this.Filtra())
    static MenuFte(x, y, ar := false) {                     ; de dónde se graba
        L := []
        for t in this.modosG
            L.Push(this.I(t, "", this.ModoFn(A_Index), this.modo = A_Index))
        if (this.modo != 2) {
            L.Push("-", this.I("Micrófono predeterminado de Windows", "", this.MicFn(""), this.NomMic() = "Predeterminado de Windows"))
            for q in this.micros
                L.Push(this.I(q[2], "", this.MicFn(q[1]), this.mic = q[1]))
        }
        if this.sel != ""
            L.Push("-", this.I("Probar el micrófono…", "", () => (this.Suelta(), this.Refresca())))
        this.Menu("fte", x, y, L, 0, 0, ar)
    }
    static ModoFn(i) => () => this.PonModo(i)
    static PonModo(i) {
        this.modo := i
        if (i = 2)
            Grab.PruebaFin()
    }
    static MicFn(id) => () => this.PonMic(id)
    static PonMic(id) {
        this.mic := id, this.micV := Grab.Vol(id)
        if Grab.prueba
            this.Prueba(), this.Prueba()
    }
    static Prueba(*) {
        Critical
        if Grab.prueba
            Grab.PruebaFin()
        else
            try Grab.PruebaVa(this.mic), this.Marcha()
            catch as e
                Grab.PruebaFin(), this.ErrorMic(e)
        this.Refresca()
    }
    static PonGlobal() {
        try Hotkey("^!g", (*) => this.Global1(), this.global ? "On" : "Off")
        catch
            this.global := false, this.Aviso("Otro programa ya usa Ctrl+Alt+G")
    }
    static Global1() {
        g := Grab.est, this.Alterna()
        SoundBeep(Grab.est ? 880 : 440, 90)
    }
    static CambiaCarp(*) {
        this.gui.Opt("+OwnDialogs"), r := DirSelect("*" this.carpeta, 3, Tr("¿Dónde se guardan las grabaciones?"))
        if (r != "")
            this.PonCarp(RTrim(r, "\"))
    }
    static PonCarp(r) {
        this.Suelta(), this.carpeta := r, this.Relee()
    }

    ; ── Textos ─────────────────────────────────────────────────────────
    static T(s, dec := true) {                              ; 1:02:03,4 · 02:03,4
        d := Integer(Max(0, s) * 10 + 0.0001), x := d // 10, h := x // 3600
        return (h ? h ":" : "") Format("{:02}:{:02}", Mod(x // 60, 60), Mod(x, 60)) (dec ? "," Mod(d, 10) : "")
    }
    static Peso(b) => b >= 1073741824 ? StrReplace(Round(b / 1073741824, 1), ".", this.Coma) " GB" : b >= 1048576 ? StrReplace(Round(b / 1048576, 1), ".", this.Coma) " MB" : Max(1, Round(b / 1024)) " KB"
    static Coma => Lengua.lang = "en" ? "." : ","            ; separador decimal según el idioma
    static meses := ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]
    static Fecha(f) {
        h := SubStr(f, 9, 2) ":" SubStr(f, 11, 2), d := SubStr(f, 1, 8)
        if (d = SubStr(A_Now, 1, 8))
            return "Hoy " h
        if (d = SubStr(DateAdd(A_Now, -1, "Days"), 1, 8))
            return "Ayer " h
        return Integer(SubStr(d, 7, 2)) " " this.meses[Integer(SubStr(d, 5, 2))] (SubStr(d, 1, 4) = A_Year ? "" : " " SubStr(d, 1, 4)) ", " h
    }

    ; ── Ventana ────────────────────────────────────────────────────────
    static Mensaje(tit, txt) => this.Pregunta(tit, txt, [["Aceptar", 0]])
    static Responde(i, *) {
        if !this.dlg
            return
        f := this.dlg.bot[i][2], this.dlg := 0, this.foco := ""
        if f
            f.Call()
        this.Refresca()
    }
    static Parte(t, w, tam) {                               ; corta un texto en renglones que entren en el ancho
        L := []
        loop parse t, "`n" {
            r := ""
            for p in StrSplit(A_LoopField, " ") {
                n := r (r = "" ? "" : " ") p
                if (Gfx.MideC(n, tam) <= w) {
                    r := n
                    continue
                }
                if (r != "")
                    L.Push(r)
                while (Gfx.MideC(p, tam) > w) {              ; rutas largas sin espacios
                    k := StrLen(p)
                    while (k > 1 && Gfx.MideC(SubStr(p, 1, k), tam) > w)
                        k--
                    L.Push(SubStr(p, 1, k)), p := SubStr(p, k + 1)
                }
                r := p
            }
            L.Push(r)
        }
        return L
    }
    static Mia(h) => h = this.hwnd
    ; El dibujo en memoria no necesita un DC de pantalla. Al abrir se prepara
    ; antes de hacer visible la ventana. WM_PAINT también usa esta misma rutina.
    static Renderiza(pw, ph) {
        if (!Gfx.g || Gfx.w != pw || Gfx.h != ph || this.escUsada != Gfx.esc)
            Gfx.Lienzo(pw, ph), this.escUsada := Gfx.esc, this.sucio := "todo"
        z := this.sucio, this.sucio := "", k := Gfx.esc
        if (z != "") {
            ah := A_TickCount, this.dt := Min(40, ah - this.tPrev), this.tPrev := ah, this.animando := this.sigue := false
            if z is Array {
                for q in z
                    this.Pinta(pw / k, ph / k, [q[1], q[2], q[3] - q[1], q[4] - q[2]])
            } else
                this.Pinta(pw / k, ph / k)
            for id, v in this.anim
                if (this.sobre == id ? v < 1 : true)
                    this.animando := true
            if this.sigue
                SetTimer(this.fCuadro, -10)
            else if this.animando
                SetTimer(this.fAnima, -10)
        }
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1)
        DllCall("GdiFlush")
    }
    static MPinta(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        if (DllCall("IsIconic", "ptr", h) || !DllCall("IsWindowVisible", "ptr", h)) {
            ; Conserva la última imagen real aunque Windows informe un tamaño de ícono.
            DllCall("ValidateRect", "ptr", h, "ptr", 0)
            return 0
        }
        if this.pintando {
            DllCall("ValidateRect", "ptr", h, "ptr", 0), this.repinta := true
            return 0
        }
        this.Medida(&pw, &ph)
        if (!Gfx.g || Gfx.w != pw || Gfx.h != ph || this.escUsada != Gfx.esc)
            this.sucio := "todo"
        if (this.sucio = "todo")
            DllCall("InvalidateRect", "ptr", h, "ptr", 0, "int", 0)
        this.pintando := true, this.repinta := false
        ps := Buffer(80, 0), dc := DllCall("BeginPaint", "ptr", h, "ptr", ps, "ptr")
        try {
            i := A_PtrSize + 4                              ; PAINTSTRUCT.rcPaint
            x := NumGet(ps, i, "int"), y := NumGet(ps, i + 4, "int")
            an := NumGet(ps, i + 8, "int") - x, al := NumGet(ps, i + 12, "int") - y
            if (dc && pw > 0 && ph > 0 && an > 0 && al > 0) {
                this.Renderiza(pw, ph)
                ; Una transición rápida puede interrumpir hasta un hilo crítico.
                this.Medida(&actualW, &actualH)
                if (actualW != pw || actualH != ph || this.escUsada != Gfx.esc)
                    this.repinta := true
                else if !this.minimizada {
                    de := Tema.falso ? Papel.Junta(x, y, an, al) : Gfx.hdc
                    DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", an, "int", al, "ptr", de, "int", x, "int", y, "uint", 0xCC0020)
                    DllCall("GdiFlush")
                }
            }
        } finally {
            DllCall("EndPaint", "ptr", h, "ptr", ps)
            this.pintando := false
        }
        if (!this.minimizada && (this.repinta || this.sucio != ""))
            this.Refresca()
        return 0
    }
    static Medida(&w, &h) {
        r := Buffer(16, 0), DllCall("GetClientRect", "ptr", this.hwnd, "ptr", r)
        w := NumGet(r, 8, "int"), h := NumGet(r, 12, "int")
    }
    static Refresca() {
        if this.listo
            Rueda.Vence(), this.sucio := "todo", DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", 0, "int", 0)
    }
    static RefrescaIds(ids*) {                              ; redibuja solo los elementos indicados
        if (this.sucio = "todo")
            return
        z := this.sucio is Array ? this.sucio : [], k := Gfx.esc
        for id in ids {
            if !this.rects.Has(id)
                continue
            r := this.rects[id], n := [r[1] - 3, r[2] - 3, r[1] + r[3] + 3, r[2] + r[4] + 3], i := z.Length
            b := Buffer(16), NumPut("int", Floor(n[1] * k), "int", Floor(n[2] * k), "int", Ceil(n[3] * k), "int", Ceil(n[4] * k), b)
            DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", b, "int", 0)
            while i > 0 {                                   ; junta las zonas que se tocan; las lejanas van por separado
                q := z[i], u := [Min(n[1], q[1]), Min(n[2], q[2]), Max(n[3], q[3]), Max(n[4], q[4])]
                if (z.Length > 4 || (u[3] - u[1]) * (u[4] - u[2]) <= 1.25 * ((n[3] - n[1]) * (n[4] - n[2]) + (q[3] - q[1]) * (q[4] - q[2])))
                    n := u, z.RemoveAt(i), i := z.Length
                else
                    i--
            }
            z.Push(n)
        }
        if z.Length
            this.sucio := z
    }
    static Anima() => this.RefrescaIds(this.sobre, this.anim*)
    static MCalcula(w, l, m, h) {
        if !this.Mia(h)
            return
        ; En ambos formatos de WM_NCCALCSIZE el primer campo es el RECT propuesto.
        ; Windows puede dejar el marco invisible por fuera del monitor. Solo
        ; recortamos el cliente, sin mover la ventana al terminar la animación.
        if (l && DllCall("IsZoomed", "ptr", h) && !DllCall("IsIconic", "ptr", h)) {
            mon := DllCall("MonitorFromRect", "ptr", l, "uint", 2, "ptr")
            mi := Buffer(40, 0), NumPut("uint", 40, mi)
            if (mon && DllCall("GetMonitorInfoW", "ptr", mon, "ptr", mi)) {
                iz := NumGet(mi, 20, "int"), ar := NumGet(mi, 24, "int")
                de := NumGet(mi, 28, "int"), ab := NumGet(mi, 32, "int")
                if (iz = NumGet(mi, 4, "int") && ar = NumGet(mi, 8, "int") && de = NumGet(mi, 12, "int") && ab = NumGet(mi, 16, "int"))
                    ab -= 1                                 ; deja acceso a la barra oculta
                iz := Max(iz, NumGet(l, 0, "int")), ar := Max(ar, NumGet(l, 4, "int"))
                de := Min(de, NumGet(l, 8, "int")), ab := Min(ab, NumGet(l, 12, "int"))
                if (de > iz && ab > ar)
                    NumPut("int", iz, "int", ar, "int", de, "int", ab, l)
            }
        }
        return 0
    }
    static XY(l) => [(l << 48 >> 48) / Gfx.esc, (l << 32 >> 48) / Gfx.esc]
    static XYp(l) {
        b := Buffer(8), NumPut("int", l << 48 >> 48, "int", l << 32 >> 48, b)
        DllCall("ScreenToClient", "ptr", this.hwnd, "ptr", b)
        return [NumGet(b, 0, "int") / Gfx.esc, NumGet(b, 4, "int") / Gfx.esc]
    }
    static MZona(w, l, m, h) {
        if !this.Mia(h)
            return
        p := this.XYp(l), this.Medida(&pw, &ph), W1 := pw / Gfx.esc, H1 := ph / Gfx.esc
        if !DllCall("IsZoomed", "ptr", h) {
            b := 6, z := (p[2] < b ? 3 : p[2] >= H1 - b ? 6 : 0) + (p[1] < b ? 1 : p[1] >= W1 - b ? 2 : 0)
            if z
                return [10, 11, 12, 13, 14, 15, 16, 17][z]
        }
        q := this.Busca(p[1], p[2])
        if (q && q.id = "w.max")
            return 9                                        ; muestra los diseños de acople de Windows 11
        return p[2] < 42 && !q ? 2 : 1
    }
    static MActivaNC(w, l, m, h) {                          ; el material no se apaga al perder el foco
        if !this.Mia(h)
            return
        ; Al recuperar el foco, Windows aprovecha este aviso para dibujar su barra de título
        ; clásica encima. Se responde con la ventana "oculta" para él, así no dibuja nada.
        e := DllCall("GetWindowLongPtrW", "ptr", h, "int", -16, "ptr")
        if (e & 0x10000000)
            DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e & ~0x10000000)
        r := DllCall("DefWindowProcW", "ptr", h, "uint", 0x86, "ptr", 1, "ptr", -1, "ptr")
        if (e & 0x10000000)
            DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e)
        return r
    }
    static MSinMarco(w, l, m, h) {
        if this.Mia(h)
            return 0
    }
    static MLimites(w, l, m, h) {                           ; tamaño mínimo, y maximizada sin tapar la barra de tareas
        if !this.Mia(h)
            return
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        q := []
        loop 8
            q.Push(NumGet(mi, A_Index * 4, "int"))          ; 1-4: monitor completo · 5-8: área de trabajo
        bt := q[8] - q[6] = q[4] - q[2] && q[7] - q[5] = q[3] - q[1]      ; barra de tareas oculta: deja 1 px para poder llamarla
        NumPut("int", q[7] - q[5], "int", q[8] - q[6] - bt, "int", q[5] - q[1], "int", q[6] - q[2], l, 8)
        NumPut("int", Min(q[7] - q[5], Round(620 * Gfx.esc)), "int", Min(q[8] - q[6], Round(480 * Gfx.esc)), l, 24)
        return 0
    }
    static MUbica(w, l, m, h) {
        if (this.Mia(h) && this.minimizada && !this.tapaVuelta && !this.abriendo
            && !(NumGet(l, 2 * A_PtrSize + 16, "uint") & 1) && NumGet(l, 2 * A_PtrSize, "int") > -30000)
            this.TaparVuelta()                               ; vuelve de minimizada: tapada hasta tener su imagen
        if (!this.Mia(h) || !Tema.falso || !Gfx.g || this.abriendo || this.minimizada)
            return
        i := 2 * A_PtrSize                                  ; WINDOWPOS.x
        if !(NumGet(l, i + 16, "uint") & 2)
            this.Adelanta(NumGet(l, i, "int"), NumGet(l, i + 4, "int"))
    }
    static MActiva(w, l, m, h) {
        if !this.Mia(h)
            return
        this.activa := (w & 0xFFFF) != 0
        if !this.activa
            this.pop := 0
        this.Refresca()
        if (this.activa && this.listo)
            SetTimer(this.fMira, 2500), SetTimer(() => this.Mira(), -200)
    }
    static MTam(w, l, m, h) {
        if !this.Mia(h)
            return
        if (w = 1) {                                        ; SIZE_MINIMIZED
            this.minimizada := true, this.copiaCompleta := false
            return
        }
        if (w != 0 && w != 2)
            return
        transicion := this.minimizada || (this.maxi != (w = 2))
        this.minimizada := false, this.maxi := w = 2, this.pop := 0
        this.Refresca()
        if (transicion && !this.abriendo && !this.pintando && DllCall("IsWindowVisible", "ptr", h))
            this.PresentaYa()
        if this.tapaVuelta
            this.TerminaVuelta()
    }
    static MDpi(w, l, m, h) {
        if !this.Mia(h)
            return
        this.dpi := w & 0xFFFF, Gfx.esc := this.dpi / 96 * this.escala / 100
        DllCall("SetWindowPos", "ptr", h, "ptr", 0, "int", x := NumGet(l, 0, "int"), "int", y := NumGet(l, 4, "int"), "int", NumGet(l, 8, "int") - x, "int", NumGet(l, 12, "int") - y, "uint", 0x14)
        return 0
    }
    static MCambio(w, l, m, h) {
        if (this.Mia(h) && w = 0x14)                        ; cambió el fondo de pantalla
            Papel.clave := "", SetTimer(this.fCuadro, -1500)
        if (this.Mia(h) && (Tema.modo = "Sistema" || Tema.acento = "Sistema"))
            SetTimer(ObjBindMethod(this, "AplicaTema"), -300)
    }
    static AplicaTema() {
        Tema.Aplica(this.hwnd), this.Refresca()
    }
    static MCursor(w, l, m, h) {
        if (!this.Mia(h) || w != h || (l & 0xFFFF) != 1)
            return
        DllCall("SetCursor", "ptr", DllCall("LoadCursor", "ptr", 0, "ptr", this.cursorI ? 32513 : 32512, "ptr"))
        return 1
    }
    static ayudas := Map("b.ajus", "Ajustes (Ctrl+,)", "b.ord", "Ordenar la lista", "b.rec", "Recortar (Ctrl+T)", "b.cop", "Copiar el archivo (Ctrl+C)", "b.car", "Mostrar en la carpeta", "b.bor", "Borrar (Supr)", "b.mas", "Más opciones", "b.nom", "Cambiar el nombre (F2)", "p.vel", "Velocidad", "p.mar", "Poner o quitar una marca (M)"
        , "p.ant", "Marca anterior, o el principio", "p.sig", "Marca siguiente", "p.atr", "Atrasar (←)", "p.ade", "Adelantar (→)", "p.play", "Reproducir o pausar (Espacio)", "z.mas", "Acercar (rueda del mouse)", "z.men", "Alejar", "g.mar", "Marcar este momento (M)", "g.pau", "Pausar o seguir (Espacio)", "g.det", "Detener y guardar (Ctrl+R)", "g.des", "Descartar"
        , "grabar", "Ctrl+R"), gAy := 0
    static sueltos := 0                                     ; movimientos seguidos con el botón suelto (ver MMueve)
    static Ayuda(ver := 1) {                                ; cartelito con el nombre del botón
        if this.gAy
            this.gAy.Destroy(), this.gAy := 0
        id := this.sobre
        if (!ver || !this.ayudas.Has(id) || !this.rects.Has(id) || this.pop || this.dlg || !this.activa || this.presion != "")
            return
        P := Tema.P, k := Gfx.esc, r := this.rects[id], t := this.ayudas[id], w := Round((Gfx.Mide(t, 12.5) + 24) * k), h := Round(30 * k)
        g := this.gAy := Gui("-Caption +ToolWindow +E0x08000020 -DPIScale +Owner" this.hwnd), g.BackColor := Format("{:06X}", P.tarjeta & 0xFFFFFF), g.MarginX := g.MarginY := 0
        dc := DllCall("GetDC", "ptr", 0, "ptr"), sis := DllCall("GetDeviceCaps", "ptr", dc, "int", 90), DllCall("ReleaseDC", "ptr", 0, "ptr", dc)
        g.SetFont("s" Round(12.5 * k * 72 / sis, 1) " c" (P.oscuro ? "F2F2F2" : "1B1B1B"), "Segoe UI"), g.Add("Text", "x0 y0 w" w " h" h " Center 0x200", t)
        b := Buffer(8), NumPut("int", Round((r[1] + r[3] / 2) * k) - w // 2, "int", Round(r[2] > 300 ? (r[2] - 38) * k : (r[2] + r[4] + 6) * k), b), DllCall("ClientToScreen", "ptr", this.hwnd, "ptr", b)
        Tema.Dwm(g.Hwnd, 33, 3), Tema.Dwm(g.Hwnd, 20, P.oscuro), g.Show("NA x" Max(0, NumGet(b, 0, "int")) " y" NumGet(b, 4, "int") " w" w " h" h)
    }
    static Busca(x, y) {
        i := this.hits.Length
        while i > 0 {
            q := this.hits[i--]
            if (x >= q.x && x < q.x + q.w && y >= q.y && y < q.y + q.h)
                return q
        }
        return 0
    }
    static MMueve(w, l, m, h) {
        if !this.Mia(h) {
            if (this.sobre != "" && !this.arrastre)
                this.PonSobre(0)
            return
        }
        Critical
        p := this.XY(l), this.mx := p[1], this.my := p[2]
        ; se soltó el botón y el aviso no llegó: lo corta, pero solo si dos movimientos seguidos lo ven suelto
        ; (justo al apretar, Windows a veces todavía no lo cuenta como apretado)
        this.sueltos := this.arrastre && !Gfx.BotonAbajo() ? this.sueltos + 1 : 0
        if (this.sueltos >= 2) {
            this.arrastre := 0, this.presion := "", this.sueltos := 0, DllCall("ReleaseCapture"), this.Refresca()
            return 0
        }
        if this.sueltos                                     ; la primera vez solo espera: no mueve nada
            return 0
        if this.arrastre {
            this.arrastre.Call(p[1], p[2])
            if !(this.presion = "barra.ajus" && Rueda.Muestra("ajus"))
                this.Refresca()
            return 0
        }
        t := Buffer(24, 0), NumPut("uint", 24, "uint", 2, "ptr", h, t), DllCall("TrackMouseEvent", "ptr", t)
        this.PonSobre(this.Busca(p[1], p[2]))
        return 0
    }
    static PonSobre(q) {
        id := q ? q.id : "", this.cursorI := q && q.texto
        if (id != this.sobre)
            this.Ayuda(0), SetTimer(this.fAyuda, this.ayudas.Has(id) ? -600 : 0), ant := this.sobre, this.sobre := id, this.RefrescaIds(ant, id)
    }
    static MSale(w, l, m, h) {
        if !this.Mia(h)
            return
        if !this.arrastre
            this.PonSobre(0)
        if (m = 0x2A2)                                      ; al salir del botón, Windows repintaba el marco clásico
            return 0
    }
    ; Con la barra de título siempre puesta, cambiar el título o el ícono hace que Windows
    ; repinte su marco clásico encima de la ventana. Se hace con la ventana "oculta" para él.
    static MSinRepinte(w, l, m, h) {
        if (!this.Mia(h) || !DllCall("IsWindowVisible", "ptr", h))
            return
        e := DllCall("GetWindowLongPtrW", "ptr", h, "int", -16, "ptr")
        DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e & ~0x10000000)
        r := DllCall("DefWindowProcW", "ptr", h, "uint", m, "ptr", w, "ptr", l, "ptr")
        DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e)
        return r
    }
    static MBaja(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        this.Ayuda(0), p := this.XY(l), q := this.Busca(p[1], p[2]), DllCall("SetCapture", "ptr", h)
        this.presion := q ? q.id : ""
        if (this.foco != "" && !this.dlg && !(q && q.id = this.foco))
            this.foco := "", this.Refresca()
        if (q && q.baja)
            q.baja.Call(p[1], p[2], m = 0x203), this.Refresca()
        else if q
            this.RefrescaIds(q.id)
        return 0
    }
    static MSube(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        p := this.XY(l), q := this.Busca(p[1], p[2]), id := this.presion
        this.presion := "", this.arrastre := 0
        DllCall("ReleaseCapture"), Critical("Off")
        if (q && q.id = id && q.fn && (SubStr(id, 1, 3) = "dlg" || id = "w.cerrar"))
            SetTimer(q.fn, -1)                              ; fuera del mensaje del mouse: puede abrir un cuadro de Windows o cerrar el programa
        else if (q && q.id = id && q.fn)
            q.fn.Call()
        this.Refresca()
        return 0
    }
    static MSuelta(w, l, m, h) {
        if this.Mia(h)
            this.arrastre := 0, this.presion := ""
    }
    static MDer(w, l, m, h) {
        if !this.Mia(h)
            return
        p := this.XY(l), this.mx := p[1], this.my := p[2], q := this.Busca(p[1], p[2])
        if (q && q.der)
            q.der.Call(), this.Refresca()
        return 0
    }
    static MRueda(w, l, m, h) {
        Critical
        d := (w << 32 >> 48) / 120, p := this.XYp(l), r := this.rects.Get("onda", 0)
        if (r && this.w && !this.pop && !this.dlg && this.vista = "edit" && p[1] >= r[1] && p[1] < r[1] + r[3] && p[2] >= r[2] && p[2] < r[2] + r[4]) {
            if (w & 4)
                a := this.v1 - this.v0, this.PonVista(this.v0 - d * a * 0.15, a), this.Refresca()
            else
                this.Zoom(d > 0 ? 1.3 : 1 / 1.3, this.v0 + (p[1] - this.ox) / this.ow * (this.v1 - this.v0))
            return 0
        }
        k := ""
        for id, q in this.lim
            if (q.max > 0 && p[1] >= q.x && p[1] < q.x + q.w && p[2] >= q.y && p[2] < q.y + q.h && (!this.pop || id = "pop") && !this.dlg)
                k := id
        if (k != "")
            Rueda.Gira(k, -d * 90)
        return 0
    }
    static MNcMueve(w, l, m, h) {
        if !this.Mia(h)
            return
        t := Buffer(24, 0), NumPut("uint", 24, "uint", 0x12, "ptr", h, t), DllCall("TrackMouseEvent", "ptr", t)
        n := w = 9 ? "w.max" : ""
        if (n != this.sobre)
            ant := this.sobre, this.sobre := n, this.gMouse := 0, this.RefrescaIds(ant, n)
        if (w = 9)                                          ; si Windows lo procesa, dibuja el botón clásico encima
            return 0
    }
    static MNcBaja(w, l, m, h) {
        if !this.Mia(h)
            return
        this.pop := 0
        if (w = 9) {
            this.presion := "w.max", this.Refresca()
            return 0
        }
    }
    static MNcSube(w, l, m, h) {
        if (this.Mia(h) && w = 9) {
            this.presion := "", this.Maximiza()
            return 0
        }
    }
    static Maximiza() => this.Estado(DllCall("IsZoomed", "ptr", this.hwnd) ? 9 : 3)
    ; Conservar WS_CAPTION permite pedir las animaciones de Windows. El marco
    ; queda a cargo de MCalcula y MZona durante toda la vida de la ventana.
    static abriendo := false, minimizada := false, copiaCompleta := false
    static AlternaAnim() {
        this.animV := !this.animV
        Tema.Dwm(this.hwnd, 3, !this.animV)
    }
    ; Al volver de minimizada, Windows a veces muestra la ventana un instante antes de tener su
    ; imagen, y se ve toda blanca. Se la tapa desde que empieza a volver hasta que ya está dibujada.
    static tapaVuelta := false, fDestapa := "", fTermina := "", tVuelta := 0, planB := true
    static TaparVuelta() {
        this.tapaVuelta := true, this.Cubre(true), this.tVuelta := A_TickCount
        this.Registro("vuelve de minimizada: tapada")
        if !this.fDestapa
            this.fDestapa := ObjBindMethod(this, "Destapa", "seguridad")
        SetTimer(this.fDestapa, -700)
    }
    ; Plan A: solo se destapa cuando la copia cubrió todo el cliente en una sola región
    static TerminaVuelta(*) {
        if !this.tapaVuelta
            return
        if !this.fTermina
            this.fTermina := ObjBindMethod(this, "TerminaVuelta")
        h := this.hwnd
        if (this.pintando || DllCall("IsIconic", "ptr", h)) {
            SetTimer(this.fTermina, -15)
            return
        }
        if Tema.falso {                                     ; vidrio propio: su pintado ya es completo
            this.PresentaYa(), this.Espera("vidrio propio")
            return
        }
        this.PresentaYa()                                   ; dibuja lo que falte, sin borrar
        for c in WinGetControlsHwnd(h)                      ; el texto (RichEdit) se pinta solo: que lo haga ya
            if DllCall("IsWindowVisible", "ptr", c)
                DllCall("RedrawWindow", "ptr", c, "ptr", 0, "ptr", 0, "uint", 0x185)
        this.copiaCompleta := false
        ok := this.CopiaPrevia(h)
        falta := this.FaltaVer(h, &tipo)
        this.Medida(&pw, &ph)
        this.Registro("copia ok=" ok " region=" tipo " sin cubrir=" falta " cliente=" pw "x" ph " buffer=" Gfx.w "x" Gfx.h)
        if (ok && falta = 0)
            this.Espera("copia completa")
        else if (A_TickCount - this.tVuelta < 600)
            SetTimer(this.fTermina, -15)
        else
            this.Destapa("sin copia completa")
    }
    ; Cuántos píxeles del cliente (sin contar los controles hijos) quedan fuera de lo que se puede pintar
    static FaltaVer(h, &tipo) {
        tipo := 0, dc := DllCall("GetDC", "ptr", h, "ptr")
        if !dc
            return -1
        sis := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", 0, "int", 0, "ptr")
        r := Buffer(16, 0), DllCall("GetClientRect", "ptr", h, "ptr", r), DllCall("MapWindowPoints", "ptr", h, "ptr", 0, "ptr", r, "uint", 2)
        todo := DllCall("CreateRectRgnIndirect", "ptr", r, "ptr")
        for c in WinGetControlsHwnd(h)
            if DllCall("IsWindowVisible", "ptr", c) {
                q := Buffer(16, 0), DllCall("GetWindowRect", "ptr", c, "ptr", q)
                hr := DllCall("CreateRectRgnIndirect", "ptr", q, "ptr"), DllCall("CombineRgn", "ptr", todo, "ptr", todo, "ptr", hr, "int", 4), DllCall("DeleteObject", "ptr", hr)
            }
        falta := -1
        if (DllCall("GetRandomRgn", "ptr", dc, "ptr", sis, "int", 4) = 1) {
            dif := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", 0, "int", 0, "ptr")
            tipo := DllCall("CombineRgn", "ptr", dif, "ptr", todo, "ptr", sis, "int", 4)
            b := Buffer(16, 0), DllCall("GetRgnBox", "ptr", dif, "ptr", b)
            falta := tipo = 1 ? 0 : (NumGet(b, 8, "int") - NumGet(b, 0, "int")) * (NumGet(b, 12, "int") - NumGet(b, 4, "int"))
            DllCall("DeleteObject", "ptr", dif)
        }
        DllCall("DeleteObject", "ptr", sis), DllCall("DeleteObject", "ptr", todo), DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        return falta
    }
    static Espera(motivo) {                                 ; dos cuadros de DWM antes de mostrarla
        DllCall("GdiFlush")
        try DllCall("dwmapi\DwmFlush")
        try DllCall("dwmapi\DwmFlush")
        this.Destapa(motivo)
    }
    static Destapa(motivo := "", *) {
        if !this.tapaVuelta
            return
        this.tapaVuelta := false, this.Cubre(false)
        SetTimer(this.fDestapa, 0)
        if this.fTermina
            SetTimer(this.fTermina, 0)
        this.Registro("destapada (" motivo ") a los " (A_TickCount - this.tVuelta) " ms")
    }
    static Registro(t) {                                    ; para diagnóstico; sin uso normal
    }
    ; Plan B: el fondo de la clase de la ventana con el color del tema, en vez del blanco
    static pincel := 0
    static PonPincel() {
        if (!this.planB || !this.hwnd)
            return
        c := Tema.P.fondo & 0xFFFFFF, cr := (c & 0xFF) << 16 | c & 0xFF00 | c >> 16
        nuevo := DllCall("gdi32\CreateSolidBrush", "uint", cr, "ptr")
        DllCall("SetClassLongPtrW", "ptr", this.hwnd, "int", -10, "ptr", nuevo, "ptr")
        for c in WinGetControlsHwnd(this.hwnd)              ; el RichEdit borra con el blanco de su clase antes de pintarse oscuro
            DllCall("SetClassLongPtrW", "ptr", c, "int", -10, "ptr", nuevo, "ptr")
        if this.pincel
            DllCall("gdi32\DeleteObject", "ptr", this.pincel)
        this.pincel := nuevo
        this.Registro("pincel de fondo " Format("{:06X}", c))
    }
    static Presenta(maximizada := false) {
        h := this.hwnd, antes := A_IsCritical
        Critical
        this.abriendo := true, this.copiaCompleta := false
        try {
            Tema.Dwm(h, 3, 1), this.Cubre(true)
            this.Medida(&pw, &ph)
            if (!maximizada && pw > 0 && ph > 0 && !this.pintando) {
                this.pintando := true, this.sucio := "todo"
                try
                    this.Renderiza(pw, ph)
                finally
                    this.pintando := false
            }
            if maximizada {
                ; Conservar el rectángulo normal para restaurar. Dibujar ya al
                ; tamaño final del área de trabajo mientras sigue cubierta.
                DllCall("ShowWindow", "ptr", h, "int", 3)
                if (!DllCall("IsZoomed", "ptr", h) && !DllCall("IsIconic", "ptr", h))
                    DllCall("ShowWindow", "ptr", h, "int", 3)
            } else {
                ; SWP_SHOWWINDOW | NOZORDER | NOMOVE | NOSIZE: se activa todavía tapada,
                ; así Windows no recalcula el marco (borde blanco) después de destaparla.
                ; El primer cuadro se copia antes de entregar el foco.
                if !DllCall("SetWindowPos", "ptr", h, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x47)
                    DllCall("ShowWindow", "ptr", h, "int", 5)
            }
            this.PresentaYa()
            try DllCall("dwmapi\DwmFlush")
        } finally {
            this.abriendo := false
            this.Cubre(false), Tema.Dwm(h, 3, !this.animV)
            Critical(antes)
        }
    }
    static PresentaYa() {
        ; RDW_INVALIDATE | RDW_NOERASE | RDW_UPDATENOW | RDW_ALLCHILDREN
        DllCall("RedrawWindow", "ptr", this.hwnd, "ptr", 0, "ptr", 0, "uint", 0x1A1)
        DllCall("GdiFlush")
    }
    static MBorra(w, l, m, h) {
        if !this.Mia(h)
            return
        ; A veces WM_ERASEBKGND se adelanta a WM_WINDOWPOSCHANGED. El DC
        ; pertenece a Windows y puede cubrir solo una parte del cliente.
        if (w && (this.abriendo || this.minimizada))
            this.CopiaPrevia(h, w)
        return 1
    }
    static MPosCambiada(w, l, m, h) {
        if !this.Mia(h)
            return
        if DllCall("IsIconic", "ptr", h)
            this.minimizada := true, this.copiaCompleta := false
        else if (this.minimizada || this.abriendo)
            this.CopiaPrevia(h)
        ; Sin valor entero para que DefWindowProc envíe WM_SIZE y WM_MOVE.
    }
    static CopiaPrevia(h, prestado := 0) {
        if (this.copiaCompleta || this.pintando || !Gfx.g || Tema.falso || this.escUsada != Gfx.esc)
            return false
        if (DllCall("IsIconic", "ptr", h) || !DllCall("IsWindowVisible", "ptr", h))
            return false
        this.Medida(&pw, &ph)
        if (Gfx.w != pw || Gfx.h != ph)
            return false
        dc := prestado ? prestado : DllCall("GetDC", "ptr", h, "ptr")
        if !dc
            return false
        try {
            r := Buffer(16, 0)
            tipo := DllCall("GetClipBox", "ptr", dc, "ptr", r)
            if (tipo < 2)
                return false
            if !DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", pw, "int", ph, "ptr", Gfx.hdc, "int", 0, "int", 0, "uint", 0xCC0020)
                return false
            DllCall("GdiFlush")
            this.copiaCompleta := tipo = 2 && !NumGet(r, 0, "int64") && NumGet(r, 8, "int") = pw && NumGet(r, 12, "int") = ph
            return true
        } finally {
            if !prestado
                DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        }
    }
    static Estado(n) {                                      ; 6 minimizar · 3 maximizar · 9 restaurar
        this.pop := 0
        DllCall("ShowWindow", "ptr", this.hwnd, "int", n)
        if (n != 6)
            this.Refresca()
    }
    static MSistema(w, l, m, h) {
        if !this.Mia(h)
            return
        k := w & 0xFFF0, n := k = 0xF020 ? 6 : k = 0xF030 ? 3 : k = 0xF120 ? 9 : 0
        if n {
            this.Estado(n)
            return 0
        }
    }
    static Adelanta(x, y) {
        this.previo := "", this.Medida(&pw, &ph)
        WinGetPos(&vx, &vy, , , this.hwnd)
        if (vx = x && vy = y || !Gfx.g || Gfx.w != pw || Gfx.h != ph || this.sucio = "todo" || DllCall("IsIconic", "ptr", this.hwnd))
            return
        Papel.Junta(0, 0, pw, ph, x, y), this.previo := x "|" y
        if GetKeyState("LButton", "P")                      ; arrastrando: espera al comienzo de un cuadro, así el movimiento y el fondo salen juntos
            try DllCall("dwmapi\DwmFlush")
    }
    static MMovida(w, l, m, h) {
        if (!this.Mia(h) || !Tema.falso)
            return
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), k := this.previo, this.previo := ""
        if (k == NumGet(b, 0, "int") "|" NumGet(b, 4, "int") && Papel.lista == Papel.Llave(h)) {      ; ya lo armó Adelanta antes de moverse
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        if (Papel.Vivo() && Gfx.g && !this.pintando && this.sucio = "" && Papel.lista == Papel.Llave(h)) {
            ; vidrio en vivo: mientras se arrastra, Windows no deja correr los temporizadores ni siempre redibuja,
            ; así que en cada movimiento se copia lo de atrás y se dibuja acá mismo
            Critical
            Papel.Junta(0, 0, Gfx.w, Gfx.h, NumGet(b, 0, "int"), NumGet(b, 4, "int"))
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        if (k == NumGet(b, 0, "int") "|" NumGet(b, 4, "int") && Papel.lista == Papel.Llave(h)) {
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        DllCall("InvalidateRect", "ptr", h, "ptr", 0, "int", 0), DllCall("UpdateWindow", "ptr", h)
    }
    static Late() {
        if (!this.activa || this.foco = "" || DllCall("IsIconic", "ptr", this.hwnd))
            return
        this.parpadeo := !this.parpadeo, this.RefrescaIds(this.foco)
    }

    ; ── Teclado ────────────────────────────────────────────────────────
    static MTecla(vk, l, m, h) {
        if !this.Mia(h)
            return
        c := GetKeyState("Ctrl", "P") || GetKeyState("Ctrl"), a := GetKeyState("Alt", "P") || GetKeyState("Alt"), s := GetKeyState("Shift", "P") || GetKeyState("Shift")
        if this.Tecla(vk, c, a, s, l & 0x40000000 != 0)
            return 0
    }
    ; devuelve true si la tecla ya se usó
    static Tecla(vk, c, a, s, rep := false) {
        if (this.dlg || this.pop)
            return this.TeclaMenu(vk, c, a, s)
        f := 0
        if (c && !a) {
            switch vk {
                case 0x52: f := rep ? 0 : () => this.Alterna()                 ; R
                case 0x46: f := () => this.VeBusca()                           ; F
                case 0xBC: f := () => this.Ajustes()
                case 0x54: f := () => this.Recorta()
                case 0x45: f := () => this.VeCarpeta()
                case 0x43: f := this.foco = "" ? () => this.CopiaArch() : 0
                case 0x57: f := () => this.Cierra()
                case 0xBB, 0x6B: f := () => this.Zoom(1.5)
                case 0xBD, 0x6D: f := () => this.Zoom(1 / 1.5)
                case 0x30, 0x60: f := () => this.w ? (this.PonVista(0, this.w.n), this.Refresca()) : 0
            }
        } else if (vk = 0x1B) {
            if (this.vista != "edit")
                this.vista := "edit"
            else if this.cuentaV
                this.CortaCuenta()
            else if (this.foco = "busca")
                this.eds["busca"].Pon(""), this.foco := "", this.Filtra()
            else if this.rec
                this.CierraRec()
            else if Repro.va
                this.Toca()
            this.Refresca()
            return true
        } else if (vk = 0x71)
            f := () => this.Renombra()
        if f {
            SetTimer(f, -1)                                 ; fuera del mensaje: puede abrir un cuadro de Windows
            return true
        }
        if (this.vista != "edit")
            return false
        if (this.foco != "")
            return this.TeclaCampo(vk, c && !a, s)
        if (c || a)
            return false
        switch vk {
            case 0x20: (rep) ? 0 : Grab.est ? this.PausaG() : this.Toca()
            case 0x4D: (rep) ? 0 : this.Marca()                                  ; M
            case 0x25: this.Salta(-1)
            case 0x27: this.Salta(1)
            case 0x24: this.IrA(0)
            case 0x23: (this.w) ? this.IrA(this.w.n) : 0
            case 0x26: (Grab.est) ? 0 : this.Mueve(-1)
            case 0x28: (Grab.est) ? 0 : this.Mueve(1)
            case 0x0D: (Grab.est) ? 0 : this.Toca()
            case 0x2E: (Grab.est) ? 0 : this.Borra()
            default: return false
        }
        return true
    }
    static VeBusca() {
        if (Grab.est || this.cuentaV)
            return
        this.vista := "edit", this.foco := "busca", e := this.eds["busca"], e.a := 0, e.c := StrLen(e.t), this.parpadeo := true, this.Refresca()
    }
    static MLetra(w, l, m, h) {
        if !this.Mia(h)
            return
        if (this.foco = "" || w < 32 || w = 127 || !this.eds.Has(this.foco) || this.pop)
            return 0
        this.eds[this.foco].Mete(Chr(w)), this.CambioCampo()
        return 0
    }
    static CambioCampo() {
        this.parpadeo := true
        if (this.foco = "busca")
            this.scr["lista"] := 0, this.Filtra()
        this.Refresca()
    }
    static TeclaCampo(vk, c, s) {
        e := this.eds[this.foco], n := StrLen(e.t)
        switch vk {
            case 0x25: e.Mueve(e.a != e.c && !s ? Min(e.a, e.c) : c ? this.Palabra(e, -1) : e.c - 1, s)
            case 0x27: e.Mueve(e.a != e.c && !s ? Max(e.a, e.c) : c ? this.Palabra(e, 1) : e.c + 1, s)
            case 0x24: e.Mueve(0, s)
            case 0x23: e.Mueve(n, s)
            case 0x08, 0x2E:
                if (c && e.a = e.c)
                    e.a := this.Palabra(e, vk = 0x08 ? -1 : 1)
                vk = 0x08 ? e.Atras() : e.Supr()
                return (this.CambioCampo(), true)
            case 0x0D:
                if this.dlg
                    return (this.Responde(1), true)
                this.foco := ""
                if this.vistos.Length
                    this.Elige(this.vistos[1].ruta)
            default:
                if !c
                    return false
                switch vk {
                    case 0x41: e.a := 0, e.c := n
                    case 0x43, 0x58:
                        if (e.a != e.c) {
                            A_Clipboard := e.Sel
                            if (vk = 0x58)
                                e.Guarda(), e.Quita(), this.CambioCampo()
                        }
                    case 0x56:
                        x := RegExReplace(A_Clipboard, "[\r\n\t]+", " "), e.Mete(SubStr(x, 1, 2000)), this.CambioCampo()
                    case 0x5A: e.Deshace(), this.CambioCampo()
                }
        }
        this.parpadeo := true, this.Refresca()
        return true
    }
    static Palabra(e, d) {
        if (d < 0)
            return RegExMatch(Sano(SubStr(e.t, 1, e.c)), "\S+\s*$", &g) ? g.Pos - 1 : 0
        return RegExMatch(e.t, "\S+\s*", &g, e.c + 1) ? g.Pos + g.Len - 1 : StrLen(e.t)
    }
    static TeclaMenu(vk, c, a, s) {
        if (q := this.pop) {
            n := q.items.Length
            switch vk {
                case 0x1B: this.pop := 0
                case 0x26, 0x28:
                    i := q.cur, d := vk = 0x26 ? -1 : 1
                    loop n {
                        i := i = 0 && d < 0 ? n : Mod(i - 1 + d + n, n) + 1
                        if this.Vale(q.items[i])
                            break
                    }
                    q.cur := i, this.PopVe()
                case 0x0D, 0x20:
                    if (q.cur && this.Vale(q.items[q.cur]))
                        this.PopElige(q.cur)
            }
            this.Refresca()
            return true
        }
        q := this.dlg
        if (vk = 0x09 && q.campos.Length > 1) {
            for x in q.campos
                if (x[1] = q.campo) {
                    q.campo := q.campos[Mod(A_Index, q.campos.Length) + 1][1]
                    break
                }
            e := this.eds[q.campo], e.a := 0, e.c := StrLen(e.t), this.foco := q.campo, this.Refresca()
            return true
        }
        if (vk = 0x1B)
            return (this.Responde(q.bot.Length), true)      ; Esc es siempre el último botón: cancelar
        if (q.campo != "") {
            for x in q.campos                               ; se eligió otro campo con el mouse
                if (x[1] = this.foco)
                    q.campo := x[1]
            this.foco := q.campo
        }
        if (q.campo != "" && vk != 0x09 && vk != 0x0D)
            return this.TeclaCampo(vk, c && !a, s)
        switch vk {
            case 0x0D, 0x20: this.Responde(q.cur)
            case 0x09, 0x27, 0x25: q.cur := Mod(q.cur - 1 + (vk = 0x25 || vk = 0x09 && s ? q.bot.Length - 1 : 1), q.bot.Length) + 1, this.Refresca()
        }
        return !(a && !c)
    }

    ; ── Menús y piezas ─────────────────────────────────────────────────
    static I(t, k, fn, on := 0, si := true) => {t: t, k: k, fn: fn, on: on, si: si}
    static Ajustes(*) {
        this.pop := 0, this.foco := "", this.vista := this.vista = "ajus" ? "edit" : "ajus", this.Refresca()
    }
    static Vale(q) => q is Object ? q.si : q != "-"
    static Alto(q) => q is Object ? (q.HasOwnProp("al") ? q.al : 32) : q != "-" ? 32 : 9
    static Menu(id, x, y, L, w := 0, cur := 0, arriba := false) {
        this.Medida(&pw, &ph), H1 := ph / Gfx.esc, W1 := pw / Gfx.esc, an := w, al := 8
        for q in L {
            al += this.Alto(q)
            if q is Object
                an := Max(an, Gfx.Mide(q.t, 13) + (q.k = "" ? 0 : Gfx.Mide(q.k, 12) + 30) + 58)
            else
                an := Max(an, Gfx.Mide(q, 14) + 58)
        }
        an := Min(an, W1 - 16), tot := al, al := Min(al, H1 - 60)
        if arriba
            y := Max(44, y - al)
        else if (y + al > H1 - 8)
            y := id = "ctx" && y - al >= 44 ? y - al : Max(44, H1 - 8 - al)
        this.scr["pop"] := 0, this.lim["pop"] := {x: 0, y: 0, w: 0, h: 0, max: Max(0, tot - al)}
        this.pop := {id: id, x: Max(8, Min(x, W1 - an - 8)), y: y, w: an, h: al, items: L, cur: cur, tot: tot}, this.PopVe()
    }
    static PopAbre(id, x, y, w, h, items, act, fn, *) {
        L := []
        for t in items
            L.Push(this.I(t, "", this.EligeFn(fn, A_Index), A_Index = act))
        this.Medida(&pw, &ph), al := items.Length * 32 + 8, H1 := ph / Gfx.esc
        this.Menu(id, x, y + h + 4 + al > H1 - 8 ? Max(44, y - al - 4) : y + h + 4, L, w, act)
    }
    static EligeFn(fn, i) => () => fn.Call(i)
    static PopVe() {                                        ; mantiene visible la opción marcada
        q := this.pop, y := 0
        if !q.cur
            return
        loop q.cur - 1
            y += this.Alto(q.items[A_Index])
        s := this.scr.Get("pop", 0)
        this.scr["pop"] := Max(0, Min(this.lim["pop"].max, y < s ? y : y + 40 > s + q.h ? y + 40 - q.h : s))
    }
    static PopElige(i) {
        f := this.pop.items[i].fn, this.pop := 0, SetTimer(() => (f.Call(), this.Refresca()), -1)
    }
    static PintaPop(W, H) {
        P := Tema.P, q := this.pop
        this.Hit("pop.fondo", 0, 0, W, H, 0, (*) => this.pop := 0, , (*) => this.pop := 0)
        this.Sombra(q.x, q.y, q.w, q.h)
        this.Hit("pop.caja", q.x, q.y, q.w, q.h)
        s := this.scr.Get("pop", 0), this.lim["pop"] := {x: q.x, y: q.y, w: q.w, h: q.h, max: Max(0, q.tot - q.h)}
        this.Clip(q.x, q.y + 1, q.w, q.h - 2), y := q.y + 4 - s
        for t in q.items {
            al := this.Alto(t)
            if (al = 9)
                Gfx.Linea(q.x + 10, y + 4.5, q.x + q.w - 10, y + 4.5, P.divisor)
            else if (y < q.y + q.h && y + al > q.y) {
                if t.si
                    this.Fondo("pop." A_Index, q.x + 4, y, q.w - 8, al - 1, 5, A_Index = q.cur ? P.sel : 0)
                aw := t.k = "" ? 0 : Gfx.Mide(t.k, 12)
                Gfx.Texto(t.t, q.x + 14, y, q.w - 46 - aw, al - 1, t.HasOwnProp("tam") ? t.tam : 13, t.si ? P.texto : P.texto3 & 0xFFFFFF | 0x55000000, 0, "n", true)
                if aw
                    Gfx.Texto(t.k, q.x + q.w - 14 - aw - (t.on ? 22 : 0), y, aw + 4, al - 1, 12, P.texto3)
                if t.on
                    Gfx.Icono("ok", q.x + q.w - 31, y + (al - 16) / 2, 15, P.acento, 1.6)
                if t.si
                    this.Hit("pop." A_Index, q.x + 4, y, q.w - 8, al - 1, ObjBindMethod(this, "PopElige", A_Index))
            }
            y += al
        }
        this.ClipFin(), this.Barra("pop")
    }
    static Sombra(x, y, w, h) {
        loop 5
            Gfx.Caja(x - A_Index, y - A_Index + 3, w + A_Index * 2, h + A_Index * 2, 8 + A_Index, 0x0C000000)
        Gfx.Caja(x, y, w, h, 8, Tema.P.tarjeta), Gfx.Borde(x, y, w, h, 8, Tema.P.borde)
    }
    static PintaDlg(W, H) {
        P := Tema.P, q := this.dlg, an := Min(440, W - 40), L := q.txt = "" ? [] : this.Parte(Lengua.Lineas(q.txt), an - 48, 13.5)   ; se traduce entero y después se corta
        Gfx.Caja(0, 0, W, H, 0, P.oscuro ? 0x78000000 : 0x40000000), this.Hit("dlg.fondo", 0, 0, W, H)
        al := 128 + L.Length * 20, x := (W - an) / 2
        for c in q.campos
            al += c[2] = "" ? 46 : 70
        y := Max(20, (H - al) / 2 - 20)
        this.Sombra(x, y, an, al)
        Gfx.Texto(q.tit, x + 24, y + 18, an - 48, 30, 18, P.texto, 0, "s"), yy := y + 58
        for t in L
            Gfx.TextoC(t, x + 24, yy, an - 44, 20, 13.5, P.texto2), yy += 20
        for c in q.campos {
            if (c[2] != "")
                Gfx.Texto(c[2], x + 24, yy - 4, an - 48, 22, 13.5, P.texto2), yy += 24
            this.Campo(c[1], x + 24, yy, an - 48, 36), yy += 46
        }
        n := q.bot.Length, bw := n = 1 ? 130 : (an - 48 - (n - 1) * 8) / n, bx := n = 1 ? x + an - 154 : x + 24
        for b in q.bot {
            id := "dlg" A_Index, pr := A_Index = 1
            this.Fondo(id, bx, y + al - 54, bw, 34, 6, pr ? P.acento : P.num)
            Gfx.Borde(bx, y + al - 54, bw, 34, 6, A_Index = q.cur && q.campo = "" ? P.texto : P.borde, A_Index = q.cur && q.campo = "" ? 1.6 : 1)
            Gfx.Texto(b[1], bx, y + al - 55, bw, 34, 13.5, pr ? P.enAcento : P.texto, 1, pr ? "s" : "n")
            this.Hit(id, bx, y + al - 54, bw, 34, ObjBindMethod(this, "Responde", A_Index)), bx += bw + 8
        }
    }
    static Siempre() {
        this.fijada := !this.fijada, WinSetAlwaysOnTop(this.fijada, this.hwnd)
        this.Aviso(this.fijada ? "Siempre visible: activado" : "Siempre visible: desactivado")
    }
    static Aviso(t) {
        this.avisoT := t, SetTimer(this.fAviso, StrLen(t) > 60 ? -5500 : -3200), this.Refresca()
    }
    static FinAviso() {
        this.avisoT := "", this.Refresca()
    }
    static Hit(id, x, y, w, h, fn := 0, baja := 0, texto := false, der := 0) {
        if this.clips.Length {
            c := this.clips[-1], x2 := Min(x + w, c[1] + c[3]), y2 := Min(y + h, c[2] + c[4])
            x := Max(x, c[1]), y := Max(y, c[2]), w := x2 - x, h := y2 - y
            if (w <= 0 || h <= 0)
                return
        }
        this.hitsN.Push({id: id, x: x, y: y, w: w, h: h, fn: fn, baja: baja, texto: texto, der: der})
    }
    static Clip(x, y, w, h) {
        if this.clips.Length {
            c := this.clips[-1], x2 := Min(x + w, c[1] + c[3]), y2 := Min(y + h, c[2] + c[4])
            x := Max(x, c[1]), y := Max(y, c[2]), w := Max(0, x2 - x), h := Max(0, y2 - y)
        }
        this.clips.Push([x, y, w, h]), Gfx.Recorte(x, y, w, h)
    }
    static ClipFin() {
        if this.clips.Length
            this.clips.Pop()
        if this.clips.Length
            Gfx.Recorte(this.clips[-1]*)
        else
            Gfx.SinRecorte()
    }
    static Brillo(id) {                                     ; 0..1, transición suave al pasar el mouse
        obj := this.sobre == id, v := this.anim.Get(id, 0)
        if (obj && v < 1)
            v := Min(1, v + (this.animV ? this.dt / 90 : 1)), this.animando := true
        else if (!obj && v > 0)
            v := Max(0, v - (this.animV ? this.dt / 160 : 1)), this.animando := true
        if v
            this.anim[id] := v
        else if this.anim.Has(id)
            this.anim.Delete(id)
        return v
    }
    static Fondo(id, x, y, w, h, r, base := 0) {
        P := Tema.P
        if Gfx.Fuera(x, y, w, h)
            return
        if base
            Gfx.Caja(x, y, w, h, r, base)
        if (this.presion == id && this.sobre == id)
            Gfx.Caja(x, y, w, h, r, P.aprieta)
        else if (v := this.Brillo(id))
            Gfx.Caja(x, y, w, h, r, (Round((P.sobre >> 24) * v) << 24) | (P.sobre & 0xFFFFFF))
    }
    static BIcono(id, x, y, w, h, ic, fn, on := false, tam := 16, r := 6) {
        this.Fondo(id, x, y, w, h, r, on ? Tema.P.sel : 0)
        Gfx.Icono(ic, x + (w - tam) / 2, y + (h - tam) / 2, tam, on ? Tema.P.acento : Tema.P.texto2, 1.35)
        this.Hit(id, x, y, w, h, fn)
    }
    static Campo(id, x, y, w, h, mono := false, mal := false) {
        P := Tema.P, e := this.eds[id], f := this.foco = id
        this.Fondo(id, x, y, w, h, 6, P.campo)
        Gfx.Borde(x, y, w, h, 6, mal ? P.peligro : f ? P.acento : P.borde, f || mal ? 1.4 : 1)
        this.Hit(id, x, y, w, h, 0, ObjBindMethod(this, "CampoBaja", id), true)
        e.Dibuja(x + 11, y, w - 22, h, 15, mono ? "m" : "n", P.texto, false, f)
    }
    static CampoBaja(id, x, y, doble) {
        e := this.eds[id], this.foco := id, this.parpadeo := true
        this.TomaTexto(e, x, doble)
    }
    static TomaTexto(e, x, doble) {
        if doble
            e.a := 0, e.c := StrLen(e.t)
        else
            e.c := e.a := e.PosDe(x), this.arrastre := (mx, my) => e.c := e.PosDe(mx)
    }
    static Combo(id, x, y, w, h, items, act, fn) {          ; lista desplegable
        P := Tema.P, ab := this.pop && this.pop.id = id
        this.Fondo(id, x, y, w, h, 6, P.num), Gfx.Borde(x, y, w, h, 6, ab ? P.texto3 : P.borde)
        Gfx.Texto(act ? items[act] : "", x + 11, y, w - 38, h, 14, P.texto, 0, "n", true)
        Gfx.Icono("combo", x + w - 27, y + (h - 15) / 2, 15, P.texto2, 1.3)
        this.Hit(id, x, y, w, h, 0, ObjBindMethod(this, "PopAbre", id, x, y, w, h, items, act, fn))
    }
    static Barra(k) {                                       ; barra de desplazamiento fina
        r := this.lim[k]
        if (r.max <= 0)
            return
        al := Max(24, r.h * r.h / (r.h + r.max)), y := r.y + 3 + (r.h - 6 - al) * this.scr.Get(k, 0) / r.max
        id := "barra." k, an := this.presion = id || this.sobre = id ? 6 : 3
        Gfx.Caja(r.x + r.w - 4 - an, y, an, al, an / 2, Tema.P.texto3)
        this.Hit(id, r.x + r.w - 14, r.y, 14, r.h, 0, ObjBindMethod(this, "BarraBaja", k, al))
    }
    static BarraBaja(k, al, x, y, doble) {                  ; arrastrar la barra con el mouse
        r := this.lim[k], util := r.h - 6 - al, y0 := r.y + 3 + util * this.scr.Get(k, 0) / r.max
        d := y >= y0 && y <= y0 + al ? y - y0 : al / 2
        mv(mx, my) {
            this.scr[k] := Max(0, Min(r.max, (my - d - r.y - 3) / Max(1, util) * r.max))
        }
        mv(x, y), this.arrastre := mv
    }
    static AbreZona(k, x, y, w, h) {
        this.zona := {x: x, y: y, w: w, h: h}, this.Clip(x, y, w, h)
        mx := this.limV.Has(k) ? this.limV[k].max : 0
        this.scr[k] := Max(0, Min(this.scr.Get(k, 0), mx))
        return y - this.scr[k] + 0.002                      ; así lo que cae justo entre dos píxeles redondea siempre para el mismo lado
    }
    static CierraZona(k, yFin) {
        z := this.zona, tot := Round(yFin - (z.y - this.scr[k]) - 0.002, 3)
        this.ClipFin()
        this.lim[k] := {x: z.x, y: z.y, w: z.w, h: z.h, max: Max(0, tot - z.h), s0: this.scr[k]}
        this.Barra(k)
        if (this.scr[k] > this.lim[k].max)
            this.sigue := true
    }
    static Titulo(t, sub, x, y) {
        Gfx.Texto(t, x, y + 16, 500, 32, 22, Tema.P.texto, 0, "s")
        Gfx.Texto(sub, x, y + 48, 900, 20, 13, Tema.P.texto3)
        return y + 78
    }
    static Ind(L, v, no := 1) {
        for q in L
            if (q = v)
                return A_Index
        return no
    }
    static Llave(id, x, y, on, fn) {
        P := Tema.P
        this.Fondo(id, x, y, 42, 22, 11, on ? P.acento : P.campo)
        if !on
            Gfx.Borde(x, y, 42, 22, 11, P.texto3)
        Gfx.Punto(x + (on ? 31 : 11), y + 11, on ? 7 : 6, on ? P.enAcento : P.texto2)
        this.Hit(id, x - 4, y - 6, 50, 34, fn)
    }
    static PonMotor(i, *) {
        Tema.motor := this.origenes[i], Tema.falla := false, Papel.clave := "", this.AplicaTema()
    }
    static PonTema(k, L, i) {
        Tema.%k% := L[i], this.AplicaTema()
    }
    static PonLetra(i) {
        Gfx.letra := i = 2 ? "Suave" : "Nítido", this.Refresca()
    }
    static PonZoom(i) {
        this.escala := this.zooms[i], Gfx.esc := this.dpi / 96 * this.escala / 100, this.Refresca()
        if DllCall("IsZoomed", "ptr", this.hwnd)            ; maximizada: conserva su tamaño
            return
        r := Buffer(16), DllCall("GetWindowRect", "ptr", this.hwnd, "ptr", r), mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", this.hwnd, "uint", 2, "ptr"), "ptr", mi)
        a := []
        loop 4
            a.Push(NumGet(mi, 16 + A_Index * 4, "int"))
        x := NumGet(r, 0, "int"), y := NumGet(r, 4, "int"), an := NumGet(r, 8, "int") - x, al := NumGet(r, 12, "int") - y
        w := Max(an, Min(a[3] - a[1], Round(620 * Gfx.esc))), h := Max(al, Min(a[4] - a[2], Round(480 * Gfx.esc)))
        if (w != an || h != al)                             ; solo crece si quedó más chica que el mínimo
            DllCall("SetWindowPos", "ptr", this.hwnd, "ptr", 0, "int", Max(a[1], Min(x, a[3] - w)), "int", Max(a[2], Min(y, a[4] - h)), "int", w, "int", h, "uint", 0x14)
    }
    static PonAc(n) {
        Tema.acento := n, this.AplicaTema()
    }
    static VidrioFn(k) => (v) => this.PonVidrio(k, Round(v * 100))
    static PonVidrio(k, v := "") {                          ; v vacío: da vuelta una llave
        if (k = "vidrioWin") {                              ; cambia el motor: se vuelve a aplicar el material
            Tema.vidrioWin := v, this.AplicaTema(), SetTimer(ObjBindMethod(this, "GuardaCfg"), -700)
            return
        }
        if (k = "todo") {                                   ; vuelve a los valores de fábrica
            for cl, d in Tema.vidrioD
                Tema.%cl% := d
            Tema.Arma(), Papel.reg := "", this.Refresca()
        } else if (v = "") {
            Tema.%k% := !Tema.%k%
            if (k = "vivo")
                this.AplicaTema()                           ; cambia si la ventana sale o no en las capturas
            else
                Papel.reg := "", this.Refresca()
        } else if (Tema.%k% != v) {
            Tema.%k% := v, Papel.reg := ""
            if (k = "capa" || k = "tinte" && Tema.UsaWindows())     ; cambian los colores de los fondos
                Tema.Arma()
            this.Refresca()
        }
        SetTimer(ObjBindMethod(this, "GuardaCfg"), -700)
    }
    static BTexto(id, x, y, w, h, t, fn, pr := false, ic := "", si := true) {      ; botón con texto
        P := Tema.P
        this.Fondo(id, x, y, w, h, 6, pr ? P.acento : P.num), Gfx.Borde(x, y, w, h, 6, P.borde), c := pr ? P.enAcento : si ? P.texto : P.texto3
        if (ic != "") {
            an := Gfx.Mide(t, 13.5) + 24, Gfx.Icono(ic, x + (w - an) / 2, y + (h - 16) / 2, 16, c, 1.4), Gfx.Texto(t, x + (w - an) / 2 + 23, y - 1, an, h, 13.5, c, 0, pr ? "s" : "n")
        } else
            Gfx.Texto(t, x, y - 1, w, h, 13.5, c, 1, pr ? "s" : "n", true)
        this.Hit(id, x, y, w, h, si ? fn : 0)
    }
    static Desliza(id, x, y, w, v, fn) {                    ; control deslizante de 0 a 1
        P := Tema.P, v := Max(0, Min(1, v)), px := x + 7 + (w - 14) * v, enc := this.sobre == id || this.presion == id
        Gfx.Caja(x + 4, y - 2, w - 8, 4, 2, P.texto3 & 0xFFFFFF | 0x60000000), Gfx.Caja(x + 4, y - 2, Max(4, px - x - 4), 4, 2, P.acento)
        Gfx.Punto(px, y, 7.5, P.tarjeta), Gfx.Aro(px, y, 7.5, P.borde, 1), Gfx.Punto(px, y, enc ? 5.4 : 4.4, P.acento)
        this.Hit(id, x - 4, y - 14, w + 8, 28, 0, ObjBindMethod(this, "DeslizaBaja", x, w, fn))
    }
    static DeslizaBaja(x, w, fn, mx, my, doble) {
        mv := (ax, ay) => fn.Call(Max(0, Min(1, (ax - x - 7) / (w - 14))))
        mv.Call(mx, my), this.arrastre := mv
    }

    ; ── Dibujo ─────────────────────────────────────────────────────────
    static Pinta(W, H, zona := 0) {
        P := Tema.P, this.hitsN := [], this.clips := [], this.limV := this.lim
        if !zona
            this.lim := Map()
        Gfx.Zona(zona)
        if !zona
            this.uCur := ""
        if zona
            this.Clip(zona*)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", Gfx.g, "int", Gfx.Suavizado())
        Gfx.Limpia(Tema.opaco ? (P.fondo | 0xFF000000) : P.fondo)
        vidrio := Tema.material = "HyperGlass" && !Tema.opaco
        if vidrio
            Gfx.Degrade(0, 0, W, 130, 0, P.oscuro ? 0x20FFFFFF : 0x50FFFFFF, 0x00FFFFFF)
        Gfx.Punto(21, 21, 6.5, 0xFFE5484D), Gfx.Texto(this.nombre, 36, 4, 220, 34, 13, P.texto, 0, "n")
        for q in [["w.cerrar", "cerrar", () => this.Cierra()], ["w.max", DllCall("IsZoomed", "ptr", this.hwnd) ? "rest" : "maxi", 0], ["w.min", "min", () => this.Estado(6)]] {
            x := W - 44 * A_Index
            if (A_Index = 1) {
                if (v := this.Brillo(q[1]))
                    Gfx.Caja(x, 0, 60, 34, 0, (Round(v * 255) << 24) | 0xC42B1C)
                c := v > 0.5 ? 0xFFFFFFFF : P.texto
            } else
                this.Fondo(q[1], x, 0, 44, 34, 0), c := P.texto
            Gfx.Icono(q[2], x + 15, 10, 14, c, 1.1), this.Hit(q[1], x, 0, 44, 34, q[3])
        }
        this.BIcono("b.ajus", W - 176, 5, 34, 30, "ajus", () => this.Ajustes(), this.vista = "ajus")
        Actualiza.Arriba(W - 186, 7)
        if (Actualiza.est = "hay")
            Gfx.Punto(W - 148, 11, 4, P.acento)
        lw := Round(Max(220, Min(300, W * 0.33)))
        this.Lado(lw, H)
        Gfx.Caja(lw, 42, W - lw + 20, H, 9, P.panel), Gfx.Borde(lw, 42, W - lw + 20, H, 9, P.borde)
        x := lw + 1, w1 := W - lw - 1, h1 := H - 43
        if (this.vista = "ajus")
            this.VAjus(x, 43, w1, h1)
        else if this.cuentaV
            this.VCuenta(x, 43, w1, h1)
        else if Grab.est
            this.VGraba(x, 43, w1, h1)
        else if (this.sel != "")
            this.VEscucha(x, 43, w1, h1)
        else
            this.VNueva(x, 43, w1, h1)
        if this.maxi {
        } else if vidrio
            Gfx.Borde(0, 0, W, H, 8, P.oscuro ? 0x38FFFFFF : 0x90FFFFFF, 1.2)
        else if !Tema.opaco
            Gfx.Borde(0, 0, W, H, 8, P.borde)
        if (this.avisoT != "") {                            ; cartel de aviso
            an := Min(w1 - 24, Gfx.Mide(this.avisoT, 13) + 36), x := lw + (W - lw - an) / 2, y := 52
            this.Sombra(x, y, an, 34), Gfx.Texto(this.avisoT, x + 12, y - 1, an - 24, 34, 13, P.texto, 1, "n", true)
        }
        if this.dlg
            this.PintaDlg(W, H)
        if this.pop
            this.PintaPop(W, H)
        this.FinPinta(zona)
    }
    static FinPinta(zona) {
        if zona
            this.ClipFin(), Gfx.Zona()
        else {
            this.hits := this.hitsN, this.rects := Map()
            for q in this.hits
                this.rects[q.id] := [q.x, q.y, q.w, q.h]
            viejos := []
            for id in this.anim
                if !this.rects.Has(id)
                    viejos.Push(id)
            for id in viejos
                this.anim.Delete(id)
        }
    }
    static Lado(lw, H) {                                    ; la lista, a la izquierda
        P := Tema.P, oc := Grab.est || this.cuentaV
        e := this.eds["busca"], this.Campo("busca", 12, 46, lw - 62, 34)
        if (e.t = "" && this.foco != "busca")
            Gfx.Icono("lupa", 22, 55, 15, P.texto3, 1.3), Gfx.Texto("Buscar", 44, 45, 120, 34, 13.5, P.texto3)
        this.BIcono("b.ord", lw - 44, 47, 34, 32, "orden", () => this.MenuOrd(lw - 44, 82))
        y0 := 88, al := H - y0 - 118, yy := this.AbreZona("lista", 0, y0, lw - 2, al)
        for o in this.vistos {
            y := yy + (A_Index - 1) * 60
            if (y > y0 + al || y + 60 < y0)
                continue
            id := "it" A_Index, on := o.ruta = this.sel
            this.Fondo(id, 8, y, lw - 18, 56, 7, on ? P.sel : 0)
            if on
                Gfx.Caja(8, y + 18, 3, 20, 1.5, P.acento)
            Gfx.TextoC(o.nom, 20, y + 7, lw - 42, 22, 14, oc ? P.texto3 : P.texto, 0, "n", true)
            d := o.dur = "" ? "…" : o.dur < 0 ? "—" : this.T(o.dur, false), Gfx.Texto(this.Fecha(o.fecha), 20, y + 29, lw - 110, 18, 12, P.texto3, 0, "n", true), Gfx.Texto(d, lw - 90, y + 29, 70, 18, 12, P.texto3, 2)
            this.Hit(id, 8, y, lw - 18, 57, 0, this.ItemBaja(o.ruta), , this.ItemMenu(o.ruta))
        }
        if !this.vistos.Length
            Gfx.Texto(this.items.Length ? "No hay grabaciones con ese nombre" : "Todavía no hay grabaciones", 12, y0 + 26, lw - 26, 24, 13, P.texto3, 1)
        this.CierraZona("lista", yy + this.vistos.Length * 60 + 4)
        y := H - 112
        if this.trab.Length {                               ; guardando
            j := this.trab[1], v := j.c ? j.c.prog : 0
            if !Gfx.Fuera(12, y - 6, lw - 24, 30)
                Gfx.Texto((this.saliendo ? "Guardando antes de cerrar… " : "Guardando… ") Round(v * 100) " %", 14, y - 8, lw - 28, 20, 12, P.texto2), Gfx.Caja(14, y + 13, lw - 30, 3, 1.5, P.borde), Gfx.Caja(14, y + 13, Max(3, (lw - 30) * v), 3, 1.5, P.acento)
            this.Hit("guarda", 12, y - 8, lw - 24, 28)
        } else {
            t := this.modo = 2 ? "Sonido de la PC" : this.modo = 3 ? "Micrófono + PC" : this.NomMic() = "Predeterminado de Windows" ? "Micrófono predeterminado" : this.NomMic()
            this.Fondo("fte", 12, y - 6, lw - 26, 30, 6), Gfx.Icono(this.modo = 2 ? "pc" : "mic", 20, y + 1, 16, P.texto2, 1.3), Gfx.Texto(t, 44, y - 7, lw - 92, 30, 12.5, oc ? P.texto3 : P.texto2, 0, "n", true)
            if !oc
                Gfx.Icono("combo", lw - 38, y + 2, 14, P.texto3, 1.3)
            this.Hit("fte", 12, y - 6, lw - 26, 30, oc ? 0 : () => this.MenuFte(12, y - 10, true))
        }
        id := "grabar", y := H - 74, an := lw - 26, g := Grab.est || this.cuentaV
        this.Fondo(id, 12, y, an, 52, 26, 0xFFD93A40)
        t := this.cuentaV ? "Cancelar" : g ? "Detener" : "Grabar", tw := Gfx.Mide(t, 16, "s"), x := 12 + (an - tw - 26) / 2
        if g
            Gfx.Caja(x, y + 19, 14, 14, 3, 0xFFFFFFFF)
        else
            Gfx.Punto(x + 7, y + 26, 7.5, 0xFFFFFFFF)
        Gfx.Texto(t, x + 25, y, tw + 8, 51, 16, 0xFFFFFFFF, 0, "s"), this.Hit(id, 12, y, an, 52, () => this.Alterna())
    }
    static ItemBaja(r) => (x, y, doble) => this.Elige(r, doble)
    static VCuenta(x, y, w, h) {
        Gfx.Texto(this.cuentaV, x, y + h / 2 - 90, w, 120, 92, Tema.P.texto, 1, "s"), Gfx.Texto("Preparate…", x, y + h / 2 + 40, w, 26, 15, Tema.P.texto3, 1)
    }
    ; sin nada elegido: de dónde grabar y prueba del micrófono
    static VNueva(x, y, w, h) {
        P := Tema.P, an := Min(620, w - 40), xi := x + (w - an) / 2, yy := this.AbreZona("nueva", x, y, w - 2, h - 2) + Max(8, (h - 450) / 2)
        Gfx.Texto("Nueva grabación", xi, yy, an, 34, 23, P.texto, 0, "s"), Gfx.Texto("¿Qué querés grabar?", xi, yy + 35, an, 22, 13.5, P.texto3), yy += 72
        cw := (an - 20) / 3
        for q in [["mic", "Micrófono", "Tu voz"], ["pc", cw < 140 ? "La PC" : "Sonido de la PC", "Lo que se escucha"], ["dos", "Los dos juntos", "Llamadas y clases"]] {
            cx := xi + (A_Index - 1) * (cw + 10), id := "md" A_Index, on := this.modo = A_Index
            this.Fondo(id, cx, yy, cw, 104, 8, on ? P.acento2 : P.fun), Gfx.Borde(cx, yy, cw, 104, 8, on ? P.acento : P.borde, on ? 1.5 : 1)
            Gfx.Icono(q[1], cx + cw / 2 - 14, yy + 14, 28, on ? P.acento : P.texto2, 1.6), Gfx.Texto(q[2], cx + 4, yy + 50, cw - 8, 22, 13.5, P.texto, 1, "s", true), Gfx.Texto(q[3], cx + 4, yy + 72, cw - 8, 20, 12, P.texto3, 1, "n", true)
            this.Hit(id, cx, yy, cw, 104, this.ModoFn2(A_Index))
        }
        yy += 122
        if (this.modo != 2) {
            Gfx.Caja(xi, yy, an, 150, 8, P.fun), Gfx.Borde(xi, yy, an, 150, 8, P.borde)
            L := ["Predeterminado de Windows"], ac := 1
            for q in this.micros {
                L.Push(q[2])
                if (q[1] = this.mic)
                    ac := A_Index + 1
            }
            this.Combo("cmic", xi + 14, yy + 14, an - 28 - 124, 36, L, ac, (i) => this.PonMic(i = 1 ? "" : this.micros[i - 1][1]))
            this.BTexto("prueba", xi + an - 128, yy + 14, 114, 36, Grab.prueba ? "Terminar" : "Probar", () => this.Prueba(), Grab.prueba != 0)
            if !(this.micV is Array)
                this.micV := Grab.Vol(this.mic)
            v := this.micV, mu := v is Array && v[2]
            Gfx.Texto(mu ? "Silenciado" : "Volumen", xi + 16, yy + 62, 90, 24, 13, mu ? P.peligro : P.texto2)
            if (v is Array)
                this.Desliza("mvol", xi + 104, yy + 74, an - 170, v[1], (f) => (Grab.PonVol(this.mic, f), this.micV := [f, false])), Gfx.Texto(Round(v[1] * 100), xi + an - 58, yy + 62, 44, 24, 13, P.texto2, 2)
            else
                Gfx.Texto("No se encontró ningún micrófono", xi + 104, yy + 62, an - 130, 24, 13, P.texto3)
            this.Nivel(xi + 16, yy + 100, an - 32), Gfx.Texto(Grab.prueba ? (Grab.nivel > 0.97 ? "Está saturando: bajá el volumen" : "Hablá normal: la barra tiene que llegar cerca del medio") : "Tocá Probar para ver si el micrófono te escucha", xi + 16, yy + 116, an - 32, 22, 12, P.texto3)
            yy += 164
        } else
            Gfx.Texto("Graba todo lo que suena en los parlantes o auriculares: videos, música, juegos y llamadas.", xi, yy, an, 22, 12.5, P.texto3, 0, "n", true), yy += 34
        if (this.modo = 3)
            Gfx.Texto("Usá auriculares, así el micrófono no toma los parlantes.", xi, yy, an, 22, 12.5, P.texto3, 0, "n", true), yy += 26
        t := StrUpper(this.fmt) (this.fmt = "wav" || this.fmt = "flac" ? "" : " · " (this.fmt = "m4a" ? Min(192, this.calidad) : this.calidad) " kbps") " · " (this.canales = 1 ? "Mono" : "Estéreo"), tw := Gfx.Mide(t, 12.5)
        Gfx.Texto(t, xi, yy, tw + 6, 24, 12.5, P.texto3), id := "camb", this.Fondo(id, xi + tw + 8, yy, 64, 24, 5), Gfx.Texto("Cambiar", xi + tw + 8, yy, 64, 23, 12.5, P.acento, 1), this.Hit(id, xi + tw + 8, yy, 64, 24, () => this.Ajustes()), yy += 34
        this.CierraZona("nueva", yy)
    }
    static ModoFn2(i) => () => this.PonModo(i)
    static Nivel(x, y, w) {
        P := Tema.P, n := 40, c := (w - (n - 1) * 3) / n, v := Grab.nivel ** 0.5 * n
        loop n
            Gfx.Caja(x + (A_Index - 1) * (c + 3), y, c, 9, 2, A_Index <= v ? (A_Index > 38 ? 0xFFE5484D : A_Index > 33 ? 0xFFE8A33D : P.acento) : P.borde)
        this.Hit("nivel", x, y - 2, w, 40)
    }
    static VGraba(x, y, w, h) {                             ; mientras graba
        P := Tema.P, pa := Grab.est = 2, rojo := 0xFFE5484D
        if !Gfx.Fuera(x, y, w, 84)
            Gfx.TextoC(this.nomG, x + 24, y + 16, w - 48, 30, 19, P.texto, 0, "s", true), Gfx.Texto(this.modosG[this.modo] "  ·  " StrUpper(this.fmt), x + 24, y + 46, w - 48, 20, 12.5, P.texto3, 0, "n", true)
        yo := y + 80, ho := h - 80 - 226, s := Grab.Seg
        if !Gfx.Fuera(x + 20, yo, w - 40, ho) {
            Gfx.Caja(x + 20, yo, w - 40, ho, 8, P.fun), Gfx.Borde(x + 20, yo, w - 40, ho, 8, P.borde)
            L := Grab.picos, n := Integer((w - 72) / 5), c := yo + ho / 2, x2 := x + w - 40, al := ho / 2 - 18
            loop Min(n, L.Length)
                a := Max(1.5, L[-A_Index] ** 0.6 * al), Gfx.Plano(x2 - A_Index * 5, c - a, 3, a * 2, pa ? P.texto3 : rojo)
            Gfx.Linea(x2 + 1, yo + 12, x2 + 1, yo + ho - 12, pa ? P.texto3 : P.texto, 1.4)
            for v in this.marcG {
                k := x2 - Round((L.Length - v * 20)) * 5
                if (k > x + 28 && k < x2)
                    Gfx.Linea(k, yo + 12, k, yo + ho - 10, P.acento, 1.2), Gfx.Punto(k, yo + 12, 3.5, P.acento)
            }
        }
        this.Hit("vivo", x + 20, yo, w - 40, ho)
        yt := yo + ho + 12, qt := s > 1 && Grab.saltea && Grab.calla > 30
        Gfx.Texto(this.T(s), x + 40, yt, w - 80, 56, 42, P.texto, 1, "s")
        t := pa ? "En pausa" : qt ? "Silencio: esperando que haya sonido" : "Grabando", tw := Gfx.Mide(t, 13)
        Gfx.Punto(x + w / 2 - tw / 2 - 5, yt + 68, 4, pa || qt ? P.texto3 : (Mod(A_TickCount, 1000) < 550 ? rojo : 0x50E5484D)), Gfx.Texto(t, x + w / 2 - tw / 2 + 6, yt + 57, tw + 12, 22, 13, P.texto2)
        this.Hit("tiempo", x + 40, yt, w - 80, 82)
        cx := x + w / 2, cy := yt + 128
        this.Redondo("g.det", cx + 74, cy, 26, "alto", () => this.Detiene(), rojo, 0xFFFFFFFF)
        this.Redondo("g.pau", cx, cy, 32, pa ? "seguir" : "pausa", () => this.PausaG(), P.acento, P.enAcento)
        this.Redondo("g.mar", cx - 74, cy, 26, "marca", () => this.Marca()), this.Redondo("g.des", cx - 136, cy, 22, "borrar", () => this.Descarta())
        if this.marcG.Length
            Gfx.Texto(this.marcG.Length = 1 ? "1 marca" : this.marcG.Length " marcas", x + 24, y + h - 36, w - 48, 20, 12.5, P.texto3, 1)
    }
    static Redondo(id, cx, cy, r, ic, fn, col := 0, tinta := 0) {
        P := Tema.P
        this.Fondo(id, cx - r, cy - r, r * 2, r * 2, r, col ? col : P.num)
        if !col
            Gfx.Aro(cx, cy, r, P.borde, 1)
        c := tinta ? tinta : P.texto, k := r * 0.36
        switch ic {
            case "play", "seguir": Gfx.Poli([cx - k * 0.72, cy - k * 1.05, cx + k * 1.12, cy, cx - k * 0.72, cy + k * 1.05], c)
            case "pausa": Gfx.Caja(cx - k * 0.9, cy - k, k * 0.62, k * 2, 1.5, c), Gfx.Caja(cx + k * 0.28, cy - k, k * 0.62, k * 2, 1.5, c)
            case "alto": Gfx.Caja(cx - k * 0.9, cy - k * 0.9, k * 1.8, k * 1.8, 2.5, c)
            default: Gfx.Icono(ic, cx - r * 0.42, cy - r * 0.42, r * 0.84, col ? c : P.texto2, 1.5)
        }
        this.Hit(id, cx - r, cy - r, r * 2, r * 2, fn)
    }
    static ox := 0, ow := 1
    static VEscucha(x, y, w, h) {                           ; una grabación
        P := Tema.P, o := this.Item(), si := this.w != 0
        if !o
            return
        nb := w > 480 ? 5 : 2, bx := x + w - 20 - nb * 38
        Gfx.TextoC(o.nom, x + 24, y + 16, bx - x - 66, 30, 19, P.texto, 0, "s", true), tw := Min(bx - x - 66, Gfx.MideC(o.nom, 19, "s") + 8)
        this.BIcono("b.nom", x + 24 + tw, y + 17, 30, 28, "lapiz", () => this.Renombra(), false, 14)
        Gfx.Texto(this.Fecha(o.fecha) "  ·  " (o.dur = "" || o.dur < 0 ? "" : this.T(o.dur, false) "  ·  ") this.Peso(o.peso) "  ·  " StrUpper(o.ext), x + 24, y + 46, bx - x - 30, 20, 12.5, P.texto3, 0, "n", true)
        for q in (nb = 5 ? [["b.rec", "tijera", () => this.Recorta()], ["b.cop", "copiar", () => this.CopiaArch()], ["b.car", "carpeta", () => this.VeCarpeta()], ["b.bor", "borrar", () => this.Borra()], ["b.mas", "puntos", 0]] : [["b.rec", "tijera", () => this.Recorta()], ["b.mas", "puntos", 0]])
            this.BIcono(q[1], bx, y + 18, 34, 34, q[2], q[3] ? q[3] : () => this.MenuItem(x + w - 220, y + 56), q[1] = "b.rec" && this.rec != 0, 17), bx += 38
        yo := y + 80, ho := h - 80 - 176
        if !Gfx.Fuera(x + 20, yo - 2, w - 40, ho + 26)
            this.PintaOnda(x + 20, yo, w - 40, ho)
        this.Hit("onda", x + 20, yo - 1, w - 40, ho + 24, 0, si ? ObjBindMethod(this, "OndaBaja") : 0)
        if si
            for v in this.marcas.Get(this.sel, []) {        ; clic en una marca: va ahí. Clic derecho: la quita
                k := this.XDe(v * this.w.sr)
                if (k >= this.ox - 1 && k <= this.ox + this.ow + 1)
                    this.Hit("mk" A_Index, k - 8, yo, 16, 22, this.MarcaFn(v), , , this.MarcaMenu(A_Index))
            }
        yt := yo + ho + 32, sr := si ? this.w.sr : 1
        if this.rec {
            r := this.rec, t := this.T(r.a / sr) " – " this.T(r.b / sr) "   (" this.T((r.b - r.a) / sr) ")"
            Gfx.Texto(t, x + 24, yt - 2, w - 48, 28, 17, P.texto, 1, "s"), this.Hit("tiempo", x + 24, yt - 2, w - 48, 30)
            Gfx.Texto("Arrastrá los bordes. Con la rueda del mouse acercás.", x + 20, yt + 26, w - 40, 20, 12, P.texto3, 1, "n", true)
            an := Min(170, (w - 60 - 46) / 3), bx := x + (w - an * 3 - 20 - 46) / 2, by := yt + 62
            this.Redondo("p.play", bx + 18, by + 18, 20, Repro.va ? "pausa" : "play", () => this.Toca(), P.acento, P.enAcento), bx += 50
            this.BTexto("r.con", bx, by, an, 36, "Conservar", () => this.Corta(false), true), this.BTexto("r.qui", bx + an + 10, by, an, 36, "Quitar", () => this.Corta(true)), this.BTexto("r.can", bx + an * 2 + 20, by, an, 36, "Cancelar", () => this.CierraRec())
            return
        }
        Gfx.Texto(si ? this.T(Repro.pos / sr) : "00:00,0", x + 24, yt - 4, w / 2 - 28, 32, 22, P.texto, 2, "s"), Gfx.Texto(si ? "/  " this.T(this.w.Dur) : "", x + w / 2 + 4, yt - 3, w / 2 - 30, 32, 15, P.texto3)
        this.Hit("tiempo", x + 24, yt - 4, w - 48, 32)
        cx := x + w / 2, cy := yt + 76
        this.Redondo("p.play", cx, cy, 30, Repro.va ? "pausa" : "play", () => this.Toca(), P.acento, P.enAcento)
        this.Redondo("p.atr", cx - 62, cy, 21, "atras", () => this.Salta(-1)), this.Redondo("p.ade", cx + 62, cy, 21, "adelante", () => this.Salta(1))
        if (w > 430)
            this.Redondo("p.ant", cx - 112, cy, 19, "ant", () => this.AMarca(-1)), this.Redondo("p.sig", cx + 112, cy, 19, "sig", () => this.AMarca(1))
        k := x + 24, t := this.VelT(Repro.vel), id := "p.vel"
        this.Fondo(id, k, cy - 16, 56, 32, 6, P.num), Gfx.Borde(k, cy - 16, 56, 32, 6, Repro.vel = 1 ? P.borde : P.acento), Gfx.Texto(t, k, cy - 17, 56, 32, 13, Repro.vel = 1 ? P.texto2 : P.acento, 1, "s"), this.Hit(id, k, cy - 16, 56, 32, () => this.MenuVel(k, cy - 16))
        if (w > 520)
            this.BIcono("p.mar", k + 62, cy - 16, 34, 32, "marca", () => this.Marca())
        va := w > 640 ? 110 : w > 520 ? 70 : 0
        if va
            Gfx.Icono(Repro.vol > 0 ? "pc" : "mudo", x + w - 24 - va - 28, cy - 9, 18, P.texto2, 1.4), this.Hit("p.mud", x + w - 24 - va - 34, cy - 15, 30, 30, () => this.PonVol(Repro.vol > 0 ? 0 : 0.8)), this.Desliza("p.vol", x + w - 24 - va, cy, va, Repro.vol, (f) => this.PonVol(f))
    }
    static MarcaFn(v) => () => this.IrA(v * this.w.sr)
    static MarcaMenu(i) => () => this.Menu("mkm", this.mx, this.my, [this.I("Quitar la marca", "", this.SacaMarca(i))])
    static XDe(f) => this.ox + (f - this.v0) / Max(1, this.v1 - this.v0) * this.ow
    static PintaOnda(x, y, w, h) {
        P := Tema.P, Gfx.Caja(x, y, w, h, 8, P.fun), Gfx.Borde(x, y, w, h, 8, P.borde), this.ox := x + 14, this.ow := w - 28, c := y + h / 2 + 4
        if !this.w {
            if (this.malo != "")
                Gfx.Texto("No se puede abrir esta grabación", x, c - 26, w, 26, 15, P.texto, 1, "s"), Gfx.Texto(this.malo, x + 20, c, w - 40, 22, 12.5, P.texto3, 1, "n", true)
            else if this.dec
                Gfx.Texto("Abriendo… " Round(this.dec.prog * 100) " %", x, c - 14, w, 26, 14, P.texto3, 1)
            return
        }
        q := this.w, n := Max(10, Integer(this.ow / 5)), a := this.v0, l := this.v1 - this.v0, k := ObjPtr(q) "|" Round(a) "|" Round(l) "|" n
        if (k != this.barC) {                               ; los picos se vuelven a mirar solo si cambió la vista
            this.barC := k, this.bars := lis := [], pq := l / n, a0 := Floor(a / pq) * pq
            loop n + 1
                lis.Push(q.Pico(a0 + (A_Index - 1) * pq, a0 + A_Index * pq))
        }
        pq := l / n, x0 := this.ox - (a - Floor(a / pq) * pq) / l * this.ow, al := h / 2 - 26, xp := this.XDe(Repro.pos), r := this.rec, ps := this.ow / n
        if r
            ra := this.XDe(r.a), rb := this.XDe(r.b)
        this.Clip(x + 6, y, w - 12, h + 24)
        if r {
            u := Max(ra, x + 6), z := Min(rb, x + w - 6)
            if (z > u)
                Gfx.Caja(u, y + 1, z - u, h - 2, 0, P.acento2)
        }
        for v in this.bars {
            k := x0 + (A_Index - 1) * ps, e := Max(1.5, v ** 0.6 * al), m := k + 1.5
            Gfx.Plano(k, c - e, 3, e * 2, r ? (m >= ra && m <= rb ? P.acento : P.texto3 & 0xFFFFFF | 0x48000000) : m <= xp ? P.acento : P.texto3)
        }
        this.ClipFin()
        for v in this.marcas.Get(this.sel, []) {
            k := this.XDe(v * q.sr)
            if (k >= this.ox - 1 && k <= this.ox + this.ow + 1)
                Gfx.Linea(k, y + 14, k, y + h - 6, P.texto2, 1), Gfx.Caja(k - 7, y + 4, 14, 14, 4, P.texto2), Gfx.Texto(A_Index, k - 12, y + 3, 24, 15, 10, P.tarjeta, 1, "s")
        }
        if (xp >= this.ox - 1 && xp <= this.ox + this.ow + 1)
            Gfx.Linea(xp, y + 8, xp, y + h - 8, P.texto, 1.6), Gfx.Punto(xp, y + 8, 4, P.texto)
        if r
            for k in [ra, rb]
                if (k >= x && k <= x + w)
                    Gfx.Caja(k - 2, y + 1, 4, h - 2, 1, P.acento), Gfx.Caja(k - 7, y + h / 2 - 16, 14, 32, 6, P.acento), Gfx.Linea(k - 2, y + h / 2 - 7, k - 2, y + h / 2 + 7, P.enAcento, 1.2), Gfx.Linea(k + 2, y + h / 2 - 7, k + 2, y + h / 2 + 7, P.enAcento, 1.2)
        s := l / q.sr, pa := 0                              ; regla de tiempo
        for v in [0.1, 0.2, 0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600, 7200]
            if (this.ow / (s / v) >= 78) {
                pa := v
                break
            }
        if pa {
            t := Ceil(a / q.sr / pa - 0.0001) * pa
            while (t <= (a + l) / q.sr + 0.0001)
                k := this.XDe(t * q.sr), Gfx.Linea(k, y + h + 2, k, y + h + 6, P.texto3), Gfx.Texto(this.T(t, pa < 1), Max(x, Min(x + w - 70, k - 35)), y + h + 5, 70, 18, 11, P.texto3, k - 35 < x ? 0 : k + 35 > x + w ? 2 : 1), t += pa
        }
        if (l < q.n)                                        ; barrita: qué parte se está viendo
            Gfx.Caja(this.ox + a / q.n * this.ow, y + h - 5, Max(12, l / q.n * this.ow), 3, 1.5, P.texto3)
    }
    static OndaBaja(x, y, doble) {
        f := (ax) => this.v0 + (ax - this.ox) / this.ow * (this.v1 - this.v0)
        if this.rec {
            r := this.rec, da := Abs(x - this.XDe(r.a)), db := Abs(x - this.XDe(r.b))
            if (Min(da, db) < 12) {
                k := da < db || da = db && x < this.XDe(r.a) ? "a" : "b"
                if Repro.va
                    this.Toca()
                m := this.w.sr // 10
                this.arrastre := (ax, ay) => (r.%k% := k = "a" ? Min(f(ax), r.b - m) : Max(f(ax), r.a + m), this.Tope())
                return
            }
        }
        this.IrA(f(x)), this.arrastre := (ax, ay) => this.IrA(f(Max(this.ox, Min(this.ox + this.ow, ax))))
    }

    ; ── Ajustes ────────────────────────────────────────────────────────
    static modos := ["Sistema", "Oscuro", "Claro"], intensidades := ["Más transparente", "Normal", "Más opaco"], origenes := ["Automático", "Windows", "Fondo de pantalla"], zooms := [90, 100, 110, 125]
    static cuentas := [0, 3, 5, 10], limites := [0, 5, 15, 30, 60, 120, 180], saltos := [5, 10, 15, 30]
    static VAjus(x, y, w, h) {
        P := Tema.P, an := Min(760, w - 40), xi := x + (w - an) / 2, wi := an, cw := Min(200, wi * 0.4)
        yy := this.AbreZona("ajus", x, y, w - 2, h - 2)
        yy := this.Titulo("Ajustes", "Se aplican al instante y quedan guardados.  ·  Versión " this.version, xi, yy) - 4
        F := (t, s, al := 62) => (Gfx.Caja(xi, yy, wi, al, 7, P.fun), Gfx.Borde(xi, yy, wi, al, 7, P.borde), Gfx.Texto(t, xi + 16, yy + 10, wi - cw - 50, 22, 14, P.texto, 0, "n", true), Gfx.Texto(s, xi + 16, yy + 32, wi - cw - 46, 18, 12, P.texto3, 0, "n", true), yy += al + 5, yy - al - 5)
        S := (t) => (Gfx.Texto(t, xi + 2, yy + 6, 300, 24, 13, P.texto2, 0, "s"), yy += 34)
        cx := xi + wi - cw - 14, K := (id, q, L, i, fn) => this.Combo(id, cx, q + 13, cw, 36, L, i, fn)
        V := (id, q, k) => this.Llave(id, xi + wi - 58, q + 20, this.%k%, () => this.%k% := !this.%k%)
        AC := () => (S("Actualizaciones"), q := F(Actualiza.Titulo, Actualiza.Detalle), Actualiza.Boton(cx, q + 13, cw), q := F("Buscar actualizaciones automáticamente", Actualiza.DetCada), this.Combo("asac", cx, q + 13, cw, 36, Actualiza.cadaT, Actualiza.Cual, (i) => Actualiza.PonCada(i)))
        AC()                                                ; siempre primero, así el botón no cambia de lugar
        S("Idioma"), K("aidm", F("Idioma de los menús y botones", "Language · Idioma"), Lengua.nombres, Lengua.lang = "en" ? 2 : 1, ObjBindMethod(this, "PonIdioma"))
        S("Grabación"), sc := this.fmt = "wav" || this.fmt = "flac"
        K("afmt", F("Formato", Map("m4a", "Liviano y se abre en cualquier lado. Recomendado", "mp3", "Lo aceptan hasta los aparatos más viejos", "wma", "El formato de Windows", "flac", "Sin pérdida, ocupa la mitad que WAV", "wav", "Sin comprimir: unos 11 MB por minuto en estéreo")[this.fmt]), ["M4A (AAC)", "MP3", "WMA", "FLAC", "WAV"], this.Ind(this.fmts, this.fmt), (i) => this.fmt := this.fmts[i])
        K("acal", F("Calidad", sc ? "Este formato siempre guarda la máxima" : this.fmt = "m4a" && this.calidad > 192 ? "En M4A el máximo de Windows es 192 kbps" : "Más calidad, archivos más grandes"), ["Voz · 96 kbps", "Buena · 128 kbps", "Alta · 192 kbps", "Máxima · 320 kbps"], this.Ind(this.cals, this.calidad, 3), (i) => this.calidad := this.cals[i])
        K("acan", F("Canales", "Mono ocupa la mitad en WAV y alcanza para la voz"), ["Mono", "Estéreo"], this.canales, (i) => this.canales := i)
        K("acue", F("Cuenta regresiva", "Tiempo para prepararte antes de que empiece"), ["No", "3 segundos", "5 segundos", "10 segundos"], this.Ind(this.cuentas, this.cuenta), (i) => this.cuenta := this.cuentas[i])
        K("alim", F("Detener sola", "Para no olvidarte la grabación prendida"), ["Nunca", "A los 5 minutos", "A los 15 minutos", "A los 30 minutos", "A la hora", "A las 2 horas", "A las 3 horas"], this.Ind(this.limites, this.limite), (i) => this.limite := this.limites[i])
        q := F("Saltear silencios", "Deja de grabar mientras no hay sonido y sigue sola"), this.Llave("asal", xi + wi - 58, q + 20, this.saltea, () => Grab.saltea := this.saltea := !this.saltea)
        q := F("Grabar desde cualquier programa", "Ctrl+Alt+G empieza y detiene, aunque la ventana esté minimizada"), this.Llave("aglo", xi + wi - 58, q + 20, this.global, () => (this.global := !this.global, this.PonGlobal()))
        S("Archivos")
        this.BTexto("acar", cx, F("Carpeta", this.carpeta) + 13, cw, 36, "Cambiar…", () => SetTimer(() => this.CambiaCarp(), -1))
        V("asel", F("Abrir al terminar", "Muestra la grabación recién hecha para escucharla"), "autoSel")
        S("Reproducción")
        K("aslt", F("Atrasar y adelantar", "Cuánto saltan los botones y las flechas"), ["5 segundos", "10 segundos", "15 segundos", "30 segundos"], this.Ind(this.saltos, this.salto, 2), (i) => this.salto := this.saltos[i])
        S("Apariencia")
        K("amat", F("Material de la ventana", Tema.material = "Sólido" ? "Tono liso, sin transparencia" : Tema.plano ? (Tema.material = "Acrílico" && Tema.motor = "Automático" && !Tema.SinTransp() ? "Gris acrílico liso, igual que en rustyfiles" : "Tono liso: tu Windows no está mostrando la transparencia") : Tema.falso ? (Papel.Vivo() ? "Vidrio en vivo: se ve lo que hay detrás de la ventana" : "Dibujado por el programa con tu fondo de pantalla") : "Dibujado por Windows"), Tema.materiales, this.Ind(Tema.materiales, Tema.material), ObjBindMethod(this, "PonTema", "material", Tema.materiales))
        K("aton", F("Color de fondo", Tema.opaco && Tema.P.oscuro ? "El de cada material, o el gris azulado del tema graphite de rustyfiles" : "Se nota en el tema oscuro y con el fondo liso"), Tema.tonos, this.Ind(Tema.tonos, Tema.tono), ObjBindMethod(this, "PonTema", "tono", Tema.tonos))
        K("amot", F("Origen del efecto", Tema.motor = "Fondo de pantalla" ? "Todos los materiales, menos Sólido, muestran tu fondo desenfocado" : "Automático elige lo mejor para cada material"), this.origenes, this.Ind(this.origenes, Tema.motor), ObjBindMethod(this, "PonMotor"))
        K("aint", F("Transparencia", Tema.opaco ? "Con este material no cambia nada: el fondo es liso" : "Cuánto se ve lo que hay detrás"), this.intensidades, this.Ind(this.intensidades, Tema.intens), ObjBindMethod(this, "PonTema", "intens", this.intensidades))
        if (Tema.material = "HyperGlass" && !Tema.plano) {   ; HyperGlass: los mismos ajustes que rustyfiles
            K("avmo", F("Motor del vidrio", Tema.vidrioWin ? Tema.porque : "Propio: todos los ajustes, quieto al arrastrar"), ["Windows", "Propio"], Tema.vidrioWin ? 1 : 2, (i) => this.PonVidrio("vidrioWin", i = 1))
            if Tema.UsaWindows() {                           ; el desenfoque lo pone Windows: solo se elige el tinte y la capa
                q := F("Configuración de HyperGlass", "Los cambios se ven al instante"), this.BTexto("avre", xi + wi - 214, q + 13, 200, 36, "Restablecer valores", () => this.PonVidrio("todo"))
                for r in [["tinte", "Tinte", "Cuánto tono del tema va encima del vidrio"], ["capa", "Capa de superficie", "Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"]] {
                    q := F(r[2], r[3]), cl := r[1]                ; ojo: no usar «k», que es la misma variable que K
                    this.Desliza("av" cl, xi + wi - 214, q + 31, 160, Tema.%cl% / 100, this.VidrioFn(cl))
                    Gfx.TextoC(Tema.%cl%, xi + wi - 50, q + 20, 36, 22, 13, P.texto2, 2)
                }
            } else {
                q := F("Ver lo que hay detrás", !Papel.vivoOk ? "Tu Windows no lo permite: se ve el fondo de pantalla" : Tema.vivo ? "En vivo: íconos y ventanas de atrás" : "Solo el fondo de pantalla. La ventana sale en las capturas")
                this.Llave("avvi", xi + wi - 58, q + 20, Tema.vivo && Papel.vivoOk, () => this.PonVidrio("vivo"))
                if Papel.Vivo() {
                    q := F("Configuración de HyperGlass", "Los cambios se ven al instante"), this.BTexto("avre", xi + wi - 214, q + 13, 200, 36, "Restablecer valores", () => this.PonVidrio("todo"))
                    for r in [["escarcha", "Escarcha", "Cuánto se desenfoca. En 0 es transparente"]
                        , ["tinte", "Tinte", "Cuánto tono del tema va encima del vidrio"]
                        , ["refraccion", "Refracción de bordes", "Cuánto desvían los bordes lo de atrás"], ["saturacion", "Saturación de color", "Qué tan intensos se ven los colores"]
                        , ["capa", "Capa de superficie", "Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"]] {
                        q := F(r[2], r[3]), cl := r[1]                ; ojo: no usar «k», que es la misma variable que K
                        this.Desliza("av" cl, xi + wi - 214, q + 31, 160, Tema.%cl% / 100, this.VidrioFn(cl))
                        Gfx.TextoC(Tema.%cl%, xi + wi - 50, q + 20, 36, 22, 13, P.texto2, 2)
                    }
                    q := F("Sin refracción si está maximizada", "Desactiva la refracción de bordes en las ventanas maximizadas"), this.Llave("avrm", xi + wi - 58, q + 20, Tema.refMax, () => this.PonVidrio("refMax"))
                    q := F("Congelar el vidrio cuando no esté al frente", "Guarda la última imagen y gasta menos"), this.Llave("avco", xi + wi - 58, q + 20, Tema.congela, () => this.PonVidrio("congela"))
                }
            }
        }
        K("amod", F("Tema", "Oscuro, claro o el que use Windows"), this.modos, this.Ind(this.modos, Tema.modo), ObjBindMethod(this, "PonTema", "modo", this.modos))
        q := F("Color de acento", Tema.acento = "Sistema" ? "Sistema (el de Windows)" : Tema.acento), px := xi + wi - 14 - Tema.ordenCol.Length * 28
        for n in Tema.ordenCol {
            c := n = "Sistema" ? 0 : 0xFF000000 | Tema.colores[n][P.oscuro ? 1 : 2], id := "ac" n, mx := px + 14
            if c
                Gfx.Punto(mx, q + 31, 9, c)
            else
                Gfx.Aro(mx, q + 31, 8.5, P.texto2, 1.4), Gfx.Texto("A", mx - 9, q + 21, 18, 19, 11, P.texto2, 1, "s")
            if (Tema.acento = n)
                Gfx.Aro(mx, q + 31, 12, P.texto, 1.6)
            else if (this.sobre == id)
                Gfx.Aro(mx, q + 31, 12, P.texto3, 1.2)
            this.Hit(id, px, q + 17, 28, 28, ObjBindMethod(this, "PonAc", n)), px += 28
        }
        K("azoo", F("Tamaño de la interfaz", "Agranda o achica menús y botones"), ["90 %", "100 %", "110 %", "125 %"], this.Ind(this.zooms, this.escala, 2), ObjBindMethod(this, "PonZoom"))
        K("alet", F("Letra de los menús", "Nítido usa el ClearType de Windows cuando el fondo es liso"), ["Nítido", "Suave"], Gfx.letra = "Suave" ? 2 : 1, ObjBindMethod(this, "PonLetra"))
        q := F("Animaciones", "Al minimizar, maximizar y pasar el mouse"), this.Llave("aani", xi + wi - 58, q + 20, this.animV, () => this.AlternaAnim())
        q := F("Siempre visible", "La ventana queda por encima de las demás"), this.Llave("afij", xi + wi - 58, q + 20, this.fijada, () => this.Siempre())
        Gfx.Texto("Hecho por EsqueletonBX con AutoHotkey 2.0.35. No necesitás instalar AutoHotkey para usarlo.", xi + 2, yy + 8, wi, 22, 12, P.texto3), yy += 44
        this.CierraZona("ajus", yy)
    }
}
; quita medio emoji de las puntas: una expresión regular no acepta caracteres cortados
Sano(s) {
    if (s != "" && (NumGet(StrPtr(s), "ushort") & 0xFC00) = 0xDC00)
        s := SubStr(s, 2)
    if (s != "" && (NumGet(StrPtr(s), (StrLen(s) - 1) * 2, "ushort") & 0xFC00) = 0xD800)
        s := SubStr(s, 1, -1)
    return s
}

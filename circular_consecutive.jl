# circular_consecutive.jl
# サンプル: (1, 2, 3, 4) のような集合があるとき、そこから k 個取り出して
#          数字が連続する組み合わせのみを抽出する。
#
# 連続とみなすルール（円環ロジック）:
#   - 集合の要素を昇順に円環上に並べる（末尾は先頭と接続）。
#   - 各要素を出発点として k 個連続で取り出す → 開始位置ごとに 1 組合せ。
#     例: S = (1, 2, 3, 4), k = 4 のとき、以下すべてが連続する組み合わせ:
#       [1, 2, 3, 4], [2, 3, 4, 1], [3, 4, 1, 2], [4, 1, 2, 3]
#   - max → min（折り返し）をまたぐウィンドウも連続とみなす。
#     例: S = (1, 2, 3, 4, 5), k = 4 のとき [3, 4, 5, 1], [4, 5, 1, 2] も有効。
#   - 集合に隙間がある場合（例: (1, 2, 4, 5)）は、内部の隙間を含むウィンドウは除外される。

module CircularConsecutive

export circular_windows, is_circular_consecutive, extract_circular_consecutive,
       build_z, show_z, z_pairs, to_bool_array, show_bool_array,
       build_z_or_patterns, show_z_or_patterns, circular_patterns, or_expression,
       OrValue, circular_or_table, print_truth_table

# ---- s（昇順ソート済み）の各要素を出発点とする k 連続の円環ウィンドウを生成 ----
function circular_windows(s::Vector{T}, k::Int) where {T}
    n = length(s)
    if k <= 0 || k > n
        return Vector{Vector{T}}()
    end
    result = Vector{Vector{T}}(undef, n)
    for i in 1:n
        # s[i] から k 個取り、末尾を過ぎたら先頭へ折り返す（mod n）
        result[i] = [s[mod(i + j - 1, n) + 1] for j in 0:(k-1)]
    end
    return result
end

# ---- 数字が連続しているか判定（円環ロジック: 最小値と最大値は連続とみなす）----
# combo は円環走査順（circular_windows が生成した順序）であること。
function is_circular_consecutive(combo::Vector{T}) where {T<:Integer}
    n = length(combo)
    mx, mn = maximum(combo), minimum(combo)
    for j in 1:(n - 1)
        a, b = combo[j], combo[j + 1]
        # 各ステップは「次の数字 (+1)」または max → min の円環折り返し（最小/最大連続）のみ許す。
        if b != a + 1 && !(a == mx && b == mn)
            return false
        end
    end
    return true
end

# ---- メイン: 集合から k 個取り出し、数字が連続する組み合わせのみを抽出 ----
function extract_circular_consecutive(set, k::Int)
    arr = sort(collect(set))           # 昇順に円環上に並べる
    windows = circular_windows(arr, k)  # 開始位置ごとに 1 ウィンドウ（計 n 件）
    filter(is_circular_consecutive, windows)
end

# ---- Boolean変数 z[a,b] による組み合わせの表現 ----
# 定義: z[a,b] = 1 ⇔ combo 内で b が a の後ろ（隣接でなくてもよい）に現れる場合、それ以外は 0。
#   例: [4,1,2,3] → z[4,1]=z[4,2]=z[4,3]=z[1,2]=z[1,3]=z[2,3]=1、それ以外は 0。
# 末尾はループしない: [4,1,2,3] では 4 が 3 より前なので z[3,4] = 0。
function build_z(combo::Vector{T}) where {T<:Integer}
    elems = sort(unique(combo))
    # 全順序ペア (a≠b) を 0 で初期化
    z = Dict{Tuple{T,T},Int}(Pair((a, b), 0) for a in elems for b in elems if a != b)
    # 組み合わせ内の「後ろに現れる」ペア（位置 i < 位置 j）をすべて 1 に設定
    n = length(combo)
    for i in 1:n
        for j in (i + 1):n
            z[(combo[i], combo[j])] = 1
        end
    end
    return z
end

# ---- z の行列表示と Boolean 表現の出力 ----
function show_z(combo::Vector{T}, z; title::String = "") where {T<:Integer}
    elems = sort(unique(combo))
    println(title, "組み合わせ: ", combo)
    # 行列表示（行=a, 列=b。z[a,a] は定義外なので 0 と表示）
    print("        ")
    for b in elems
        print(rpad(string(b), 4))
    end
    println()
    for a in elems
        print(rpad("z[$a]", 8))
        for b in elems
            print(rpad(string(get(z, (a, b), 0)), 4))
        end
        println()
    end
    # Boolean 表現: z=1 のペアを列挙（それ以外はすべて 0）
    ones = [(a, b) for ((a, b), v) in sort(collect(z)) if v == 1]
    expr = join(["z[$(a),$b]=1" for (a, b) in ones], " ∧ ")
    println("  表現: ", expr, "   （それ以外の z[a,b] はすべて 0: ", length(z) - length(ones), " 件）")
end

# ---- z[a,b] の固定座標系: 集合 S の全順序ペア (a≠b) を行優先順に並べる ----
# 異なる組み合わせ（例: [1,2,3,4] と [2,3,4,1]）を同じ配列位置で比較できるようにする。
function z_pairs(elems::Vector{T}) where {T}
    [(a, b) for a in elems for b in elems if a != b]
end

# ---- combo を Bool 配列として表現（z_pairs(elems) の固定座標系）----
# true ⇔ b が combo 内で a の後ろ（隣接でなくてもよい）に現れる。末尾はループしない。
# 前提: combo ⊆ elems（elems = sort(collect(S))）。任意の要素型で動作する。
function to_bool_array(combo::Vector{T}, elems::Vector{T}) where {T}
    n = length(combo)
    after = Set{Tuple{T,T}}((combo[i], combo[j]) for i in 1:n for j in (i + 1):n)
    [in(p, after) for p in z_pairs(elems)]
end

# ---- Bool 配列をペアラベル付きで表示 ----
function show_bool_array(combo::Vector{T}, elems::Vector{T}; title::String = "") where {T}
    pairs = z_pairs(elems)
    arr = to_bool_array(combo, elems)
    println(title, "組み合わせ: ", combo)
    # 行（a）ごとにラベルと値を対応付けて表示
    rows = Dict{T,Vector{Int}}()
    for (i, p) in enumerate(pairs)
        push!(get!(rows, p[1], Int[]), i)
    end
    label_lines = String[]
    value_lines = String[]
    for a in elems
        idxs = rows[a]
        push!(label_lines, join(["z[$(pairs[j][1]),$(pairs[j][2])]" for j in idxs], " "))
        push!(value_lines, join([string(arr[j]) for j in idxs], " "))
    end
    w = maximum(length.(label_lines)) + 2
    for (l, v) in zip(label_lines, value_lines)
        println("  ", rpad(l, w), v)
    end
    # コンパクト形式（1=true, 0=false）と true の個数
    compact = join(string.(Int.(arr)), "")
    println("  Bool配列: ", arr)
    println("  コンパクト: ", compact, "   (true: ", count(arr), " 件)")
end

# ---- z[a,b] をパターン指標の論理和で表現する ----
# patterns[i] はパターン i（有効な組み合わせの1つ）; elems = sort(collect(S))。
# x_i = 「パターン i が選択された」ことを示す指標変数（高々 1 つが 1）。
# 戻り値: Dict[(a,b)] -> [i_1, ..., i_m] で、z[a,b] = x_{i_1} + ... + x_{i_m}（論理和）を意味する。
#   リストが空なら常に false。要素型（Integer 以外も可）・n・k を問わず汎用的に動作する。
function build_z_or_patterns(patterns::Vector{<:Vector{T}}, elems::Vector{T}) where {T}
    pairs = z_pairs(elems)
    or_map = Dict{Tuple{T,T},Vector{Int}}(p => Int[] for p in pairs)
    if isempty(patterns)
        return or_map
    end
    # M[j, i] = true ⇔ パターン i において位置 j のペアが true（n_pairs × P 行列）
    M = hcat([to_bool_array(combo, elems) for combo in patterns]...)
    for (j, p) in enumerate(pairs)
        or_map[p] = findall(M[j, :])
    end
    return or_map
end

# ---- 表示: パターン凡例 + クロス集計表 + 論理和の式 ----
function show_z_or_patterns(patterns::Vector{<:Vector{T}}, elems::Vector{T}; title::String = "", cross_tab::Bool = true) where {T}
    pairs = z_pairs(elems)
    P = length(patterns)
    println(title, " （パターン ", P, " 件）")
    for i in 1:P
        println("  x$i = ", patterns[i])
    end
    or_map = build_z_or_patterns(patterns, elems)
    if cross_tab && P > 0
        # クロス集計: 行=z[a,b], 列=パターン指標（true/false）+ その論理和
        M = hcat([to_bool_array(combo, elems) for combo in patterns]...)
        wcol = max(6, ndigits(P) + 2)
        print("  ")
        for i in 1:P
            print(rpad(string("x$i"), wcol))
        end
        println()
        for (j, p) in enumerate(pairs)
            a, b = p
            idxs = or_map[p]
            print(rpad("z[$a,$b]", 9))
            for i in 1:P
                print(rpad(string(M[j, i]), wcol))
            end
            if isempty(idxs)
                println()
            else
                println("   → ", join(["x$i" for i in idxs], " + "))
            end
        end
    end
    # 論理和の式（パターン表記）: z[a,b] = pattern(...) + pattern(...)
    for (p, idxs) in sort(collect(or_map))
        a, b = p
        if isempty(idxs)
            println("  z[$a,$b] = false")
        else
            rhs = join(["pattern($(patterns[i]))" for i in idxs], " + ")
            println("  z[$a,$b] = ", rhs)
        end
    end
end

# ---- 汎用版: 任意の要素型に対する有効パターン列 ----
# Integer 入力: extract_circular_consecutive と同じ（隙間をまたぐウィンドウは除外）。
# その他の型（String, Float64, Tuple など）: 円環上の隣接性のみで判定し、全ウィンドウが有効。
function circular_patterns(input; k::Int = length(collect(input)))
    arr = sort(collect(input))
    if !isempty(arr) && all(x -> x isa Integer, arr)
        return extract_circular_consecutive(arr, k)   # 既存処理を再利用（隙間フィルタ）
    end
    return circular_windows(arr, k)                    # 非整数: 全ウィンドウが有効
end

# ---- シンボル列から論理和の式を作る ----
# 0 個 → false; 1 個 → Symbol (:x2); 複数 → Expr（表示: :(:x1 + :x3)）
function or_expression(syms::Vector{Symbol})
    if isempty(syms)
        return false
    elseif length(syms) == 1
        return syms[1]
    end
    Expr(:call, :+, [QuoteNode(s) for s in syms]...)
end

# ---- ORテーブルに格納する値の型（Matrix{Any} を避けるための具体ユニオン）----
# false = いかなるパターンでも true にしない; Symbol (:x1) / Expr (:(x1 + x2)) = true にするパターンの論理和。
const OrValue = Union{Bool, Symbol, Expr}

# ---- メイン: 順列 + パターンシンボル → 論理和を格納した2次元配列 ----
# input   : 任意のシーケンス（順列）。整数 / 文字列 / 実数 / タプル すべて可。
#           要素は昇順にソートして円環上に並べる。
# symbols : 有効パターンごとに 1 つのシンボル（x_i = 「パターン i が選択された」指標変数）。
# k       : 取り出す個数（既定: length(input) すなわち全順列）。
# 戻り値: n×n の2次元配列 (Matrix{OrValue}, OrValue = Union{Bool,Symbol,Expr}) — 行 i / 列 j が z[elems[i], elems[j]] に対応。
#   z[1,3] と z[3,1] のような順序ペアの両方を含む（[i,j] と [j,i]）。
#   false = いかなるパターンでも true にしない; Symbol/Expr = true にするパターンの論理和。
#   対角成分 (z[a,a]) は定義外なので false。
function circular_or_table(input, symbols; k::Int = length(collect(input)))
    elems_in = collect(input)
    if isempty(elems_in)
        return Matrix{OrValue}(undef, 0, 0)
    end
    syms = [Symbol(s) for s in collect(symbols)]
    arr = sort(elems_in)                        # 円環上に並べる（昇順）
    patterns = circular_patterns(arr; k=k)      # 有効パターン（既存処理を再利用）
    P = length(patterns)
    if P > 0 && length(syms) < P
        throw(ArgumentError("symbols は $(length(syms)) 件だが、有効パターンは $P 件ある"))
    end
    or_map = build_z_or_patterns(patterns, arr) # 再利用: Dict[(a,b)] -> [パターン番号]
    n = length(arr)
    table = Matrix{OrValue}(undef, n, n)
    for i in 1:n
        for j in 1:n
            if i == j
                table[i, j] = false             # z[a,a] は定義外 → false
            else
                idxs = or_map[(arr[i], arr[j])]
                table[i, j] = or_expression(syms[idxs])
            end
        end
    end
    return table
end

# ---- truth_table を2次元行列で表示（行=a, 列=b。z[1,3]/z[3,1] の両方が見える）----
function print_truth_table(input, tt::AbstractMatrix)
    arr = sort(collect(input))
    n = length(arr)
    if n == 0
        println("  （空）")
        return
    end
    cells = [sprint(show, tt[i, j]) for i in 1:n, j in 1:n]
    wcol = maximum(length.(cells)) + 2
    print("        ")
    for b in arr
        print(rpad(string(b), wcol))
    end
    println()
    for (i, a) in enumerate(arr)
        print(rpad("z[$a]", 8))
        for j in 1:n
            print(rpad(cells[i, j], wcol))
        end
        println()
    end
end


# ================= サンプル実行 =================
if (abspath(PROGRAM_FILE) == @__FILE__) || (basename(abspath(PROGRAM_FILE)) == "terminalserver.jl")
    S = (1, 2, 3, 4)   # 集合
    k = 4              # 取り出す個数

    result = extract_circular_consecutive(S, k)

    println("集合: ", S)
    println("取り出す個数 k = ", k)
    println("連続する組み合わせ（", length(result), "件）:")
    for r in result
        println("  ", r)
    end

    # ---- 補足の例: 大きい集合で円環の挙動を確認 ----
    println()
    println("--- 補足の例: S = (1, 2, 3, 4, 5), k = 4 ---")
    S2 = (1, 2, 3, 4, 5)
    result2 = extract_circular_consecutive(S2, 4)
    println("連続する組み合わせ（", length(result2), "件）:")
    for r in result2
        println("  ", r)
    end

    # ---- 補足の例: 隙間のある集合（フィルタの挙動）----
    println()
    println("--- 補足の例: S = (1, 2, 3, 5), k = 3 ---")
    S3 = (1, 2, 3, 5)
    result3 = extract_circular_consecutive(S3, 3)
    println("連続する組み合わせ（", length(result3), "件）:")
    for r in result3
        println("  ", r)
    end

    # ---- Boolean変数 z[a,b] による組み合わせの表現: S = (1, 2, 3, 4), k = 4 ----
    println()
    println("--- Boolean変数 z[a,b] による表現: S = (1, 2, 3, 4), k = 4 ---")
    for combo in result
        show_z(combo, build_z(combo))
        println()
    end

    # ---- 対象の組み合わせ [1, 2, 3, 4] を Boolean変数で表現 ----
    target = [1, 2, 3, 4]
    z_target = build_z(target)
    show_z(target, z_target, title="対象 ")

    # 末尾はループしない: [1,2,3,4] では 1 が 4 より前なので z[4,1] = 0（z[1,4] = 1）。
    println()
    println("※ 末尾ループなし: [1,2,3,4] のとき z[4,1] = 0（1 は 4 より前）")

    # ---- Bool 配列による表現: S = (1, 2, 3, 4), k = 4 ----
    # 固定座標系: z[1,2] z[1,3] z[1,4] | z[2,1] z[2,3] z[2,4] | z[3,1] z[3,2] z[3,4] | z[4,1] z[4,2] z[4,3]
    println()
    println("--- Bool 配列による表現: S = (1, 2, 3, 4), k = 4 ---")
    elems_S = sort(collect(S))
    for combo in result
        show_bool_array(combo, elems_S)
        println()
    end

    # ---- 例の追加: S = (1, 2, 3, 4, 5), k = 4（折り返しペアを含む）----
    println("--- Bool 配列による表現: S = (1, 2, 3, 4, 5), k = 4 ---")
    elems_S2 = sort(collect(S2))
    for combo in result2
        show_bool_array(combo, elems_S2)
        println()
    end

    # ---- 例の追加: S = (1, 2, 3, 5), k = 3（隙間あり）----
    println("--- Bool 配列による表現: S = (1, 2, 3, 5), k = 3 ---")
    elems_S3 = sort(collect(S3))
    for combo in result3
        show_bool_array(combo, elems_S3)
        println()
    end

    # ---- z[a,b] をパターン指標の論理和で表現 ----
    # x_i = 「パターン i が選択された」ことを示す指標変数（高々 1 つが 1）
    show_z_or_patterns(result, elems_S; title="--- 論理和による表現: S = (1, 2, 3, 4), k = 4 ---")

    println()
    show_z_or_patterns(result2, elems_S2; title="--- 論理和による表現: S = (1, 2, 3, 4, 5), k = 4 ---")

    # ---- 一般 N: 要素数 n・k を問わず動作（S = (1:n), k = n の例）----
    for n in 6:7
        Sn = Tuple(1:n)
        resn = extract_circular_consecutive(Sn, n)
        println()
        show_z_or_patterns(resn, sort(collect(Sn)); title="--- 一般 N: S = (1:$n), k = $n ---", cross_tab=false)
    end

    # ---- circular_or_table: 順列 + パターンシンボル → 論理和を格納した配列 ----
    println()
    println("--- circular_or_table([1, 2, 3, 4], [:x1..:x4]) ---")
    pats = circular_patterns([1, 2, 3, 4])
    for (i, p) in enumerate(pats)
        println("  pattern $i = ", p)
    end
    tt = circular_or_table([1, 2, 3, 4], [:x1, :x2, :x3, :x4])
    print_truth_table([1, 2, 3, 4], tt)

    # ---- 3要素のベクトル入力 ----
    println()
    println("--- circular_or_table([1, 2, 3], [:x1..:x3]) ---")
    pats_3 = circular_patterns([1, 2, 3])
    for (i, p) in enumerate(pats_3)
        println("  pattern $i = ", p)
    end
    tt_3 = circular_or_table([1, 2, 3], [:x1, :x2, :x3])
    print_truth_table([1, 2, 3], tt_3)

    # ---- 5要素のベクトル入力 ----
    println()
    println("--- circular_or_table([1, 2, 3, 4, 5], [:x1..:x5]) ---")
    pats_5 = circular_patterns([1, 2, 3, 4, 5])
    for (i, p) in enumerate(pats_5)
        println("  pattern $i = ", p)
    end
    tt_5 = circular_or_table([1, 2, 3, 4, 5], [:x1, :x2, :x3, :x4, :x5])
    print_truth_table([1, 2, 3, 4, 5], tt_5)

    # ---- 文字列配列入力 ----
    println()
    println("--- circular_or_table([\"A\", \"B\", \"C\", \"D\"], [:xA..:xD]) ---")
    pats_A = circular_patterns(["A", "B", "C", "D"])
    for (i, p) in enumerate(pats_A)
        println("  pattern $i = ", p)
    end
    tt_A = circular_or_table(["A", "B", "C", "D"], [:xA, :xB, :xC, :xD])
    print_truth_table(["A", "B", "C", "D"], tt_A)

    # ---- 実数配列入力 ----
    println()
    println("--- circular_or_table([1.0, 1.5, 2.0, 3.0], [:x1..:x4]) ---")
    pats_f = circular_patterns([1.0, 1.5, 2.0, 3.0])
    for (i, p) in enumerate(pats_f)
        println("  pattern $i = ", p)
    end
    tt_f = circular_or_table([1.0, 1.5, 2.0, 3.0], [:x1, :x2, :x3, :x4])
    print_truth_table([1.0, 1.5, 2.0, 3.0], tt_f)

    # ---- タプル配列入力（n=3）----
    println()
    println("--- circular_or_table([(1.0,2.0),(3.0,3.5),(4.1,5.1)], [:x1..:x3]) ---")
    tup = [(1.0, 2.0), (3.0, 3.5), (4.1, 5.1)]
    pats_t = circular_patterns(tup)
    for (i, p) in enumerate(pats_t)
        println("  pattern $i = ", p)
    end
    tt_t = circular_or_table(tup, [:x1, :x2, :x3])
    print_truth_table(tup, tt_t)
end

end # module CircularConsecutive

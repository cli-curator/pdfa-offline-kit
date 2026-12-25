package main

import (
	"bytes"
	_ "embed"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

//go:embed catalog.json
var catalogBytes []byte

type Entry struct {
	Code        string   `json:"code"`
	Alias       string   `json:"alias"`
	Group       string   `json:"group"`
	Name        string   `json:"name"`
	Pkg         string   `json:"pkg"`
	Bin         string   `json:"bin"`
	Args        []string `json:"args"`
	DefaultArgs []string `json:"default_args"`
	Input       string   `json:"input"`
	Out         string   `json:"out"`
	OutFlag     string   `json:"out_flag"`
	AutoOut     string   `json:"auto_out"`
	Desc        string   `json:"desc"`
	Example     string   `json:"example"`
}

type Flow struct {
	Code  string   `json:"code"`
	Alias string   `json:"alias"`
	Name  string   `json:"name"`
	Desc  string   `json:"desc"`
	Steps []string `json:"steps"`
}

type Catalog struct {
	Version string  `json:"version"`
	Codes   []Entry `json:"codes"`
	Flows   []Flow  `json:"flows"`
}

var cat Catalog

type Opts struct {
	JSON    bool
	Dry     bool
	Verbose bool
	Quiet   bool
	Out     string
}

type Result struct {
	Code      string   `json:"code"`
	Bin       string   `json:"bin"`
	Argv      []string `json:"argv"`
	OK        bool     `json:"ok"`
	Exit      int      `json:"exit"`
	ElapsedMS int64    `json:"elapsed_ms"`
	FileOut   string   `json:"file_out,omitempty"`
	Stdout    string   `json:"stdout,omitempty"`
	Stderr    string   `json:"stderr,omitempty"`
	Error     string   `json:"error,omitempty"`
	Skipped   bool     `json:"skipped,omitempty"`
}

type FlowResult struct {
	Flow string   `json:"flow"`
	OK   bool     `json:"ok"`
	Exit int      `json:"exit"`
	Steps []Result `json:"steps"`
}

func load() {
	if err := json.Unmarshal(catalogBytes, &cat); err != nil {
		fmt.Fprintln(os.Stderr, "目录损坏:", err)
		os.Exit(2)
	}
}

func findCode(s string) (Entry, bool) {
	for _, e := range cat.Codes {
		if strings.EqualFold(e.Code, s) || strings.EqualFold(e.Alias, s) {
			return e, true
		}
	}
	return Entry{}, false
}

func findFlow(s string) (Flow, bool) {
	for _, f := range cat.Flows {
		if strings.EqualFold(f.Code, s) || strings.EqualFold(f.Alias, s) {
			return f, true
		}
	}
	return Flow{}, false
}

func parseFlags(args []string) (Opts, []string) {
	var o Opts
	var rest []string
	stop := false
	for i := 0; i < len(args); i++ {
		a := args[i]
		if stop {
			rest = append(rest, a)
			continue
		}
		switch {
		case a == "--":
			stop = true
		case a == "--json":
			o.JSON = true
		case a == "--dry":
			o.Dry = true
		case a == "-v" || a == "--verbose":
			o.Verbose = true
		case a == "-q" || a == "--quiet":
			o.Quiet = true
		case a == "-o" || a == "--out":
			if i+1 < len(args) {
				i++
				o.Out = args[i]
			}
		case strings.HasPrefix(a, "--out="):
			o.Out = strings.TrimPrefix(a, "--out=")
		default:
			rest = append(rest, a)
		}
	}
	return o, rest
}

func expand(inputs []string) []string {
	var out []string
	for _, a := range inputs {
		if strings.ContainsAny(a, "*?[") {
			ms, err := filepath.Glob(a)
			if err == nil && len(ms) > 0 {
				out = append(out, ms...)
				continue
			}
		}
		out = append(out, a)
	}
	return out
}

func deriveOut(in, suffix string) string {
	if in == "" {
		return ""
	}
	ext := filepath.Ext(in)
	base := strings.TrimSuffix(in, ext)
	if ext == "" {
		base = in
	}
	return base + suffix
}

func normOut(e Entry) string {
	if e.Out == "" {
		return "stdout"
	}
	return e.Out
}

func assemble(e Entry, args []string, o Opts) ([]string, string, error) {
	argv := append([]string{}, e.Args...)
	argv = append(argv, e.DefaultArgs...)
	args = expand(args)
	outPath := o.Out

	switch normOut(e) {
	case "file":
		if outPath == "" && e.AutoOut != "" && len(args) > 0 {
			outPath = deriveOut(args[0], e.AutoOut)
		}
		argv = append(argv, args...)
		if outPath != "" {
			if e.OutFlag != "" {
				argv = append(argv, e.OutFlag, outPath)
			} else {
				argv = append(argv, outPath)
			}
		}
	case "stdout":
		argv = append(argv, args...)
	default: // any
		argv = append(argv, args...)
		if outPath != "" {
			argv = append(argv, "-o", outPath)
		}
	}
	return argv, outPath, nil
}

func runEntry(e Entry, args []string, o Opts) Result {
	argv, outPath, err := assemble(e, args, o)
	res := Result{Code: e.Code, Bin: e.Bin, Argv: argv}
	if err != nil {
		res.Error = err.Error()
		res.Exit = 2
		return res
	}
	if _, err := exec.LookPath(e.Bin); err != nil {
		res.Error = fmt.Sprintf("缺少 %s（属于 %s）；请装对应包后再调用", e.Bin, e.Pkg)
		res.Exit = 3
		return res
	}
	if o.Verbose || o.Dry {
		fmt.Fprintf(os.Stderr, "$ %s %s\n", e.Bin, strings.Join(argv, " "))
	}
	if o.Dry {
		res.OK = true
		return res
	}
	cmd := exec.Command(e.Bin, argv...)
	var outBuf, errBuf bytes.Buffer
	cmd.Stdout = &outBuf
	cmd.Stderr = &errBuf
	t0 := time.Now()
	err = cmd.Run()
	res.ElapsedMS = time.Since(t0).Milliseconds()
	res.Stdout = outBuf.String()
	res.Stderr = errBuf.String()
	if err != nil {
		var ee *exec.ExitError
		if errors.As(err, &ee) {
			res.Exit = ee.ExitCode()
		} else {
			res.Exit = 1
			res.Error = err.Error()
		}
	} else {
		res.OK = true
	}
	// stdout 型输出统一支持 -o，不必每个工具各记各的重定向写法
	if normOut(e) == "stdout" && outPath != "" && res.OK {
		if err := os.WriteFile(outPath, []byte(res.Stdout), 0644); err != nil {
			res.OK = false
			res.Exit = 1
			res.Error = err.Error()
		} else {
			res.FileOut = outPath
			res.Stdout = ""
		}
	}
	if normOut(e) == "file" && outPath != "" {
		res.FileOut = outPath
	}
	return res
}

func printResult(r Result, o Opts, header string) {
	if o.Quiet {
		return
	}
	if o.Dry {
		return
	}
	if header != "" {
		fmt.Println(header)
	}
	if r.Stdout != "" {
		fmt.Print(r.Stdout)
	}
	if r.Stderr != "" {
		fmt.Fprint(os.Stderr, r.Stderr)
	}
	if r.FileOut != "" {
		fmt.Fprintf(os.Stderr, "→ %s\n", r.FileOut)
	}
	if r.Error != "" {
		fmt.Fprintln(os.Stderr, r.Error)
	}
}

func runFlow(f Flow, args []string, o Opts) FlowResult {
	args = expand(args)
	fr := FlowResult{Flow: f.Code}
	for i, step := range f.Steps {
		e, ok := findCode(step)
		if !ok {
			continue
		}
		if _, err := exec.LookPath(e.Bin); err != nil {
			r := Result{Code: e.Code, Bin: e.Bin, Exit: 3, Skipped: true,
				Error: fmt.Sprintf("跳过 %s：缺 %s（%s）", e.Code, e.Bin, e.Pkg)}
			fr.Steps = append(fr.Steps, r)
			if !o.JSON {
				fmt.Fprintln(os.Stderr, r.Error)
			}
			continue
		}
		stepArgs := args
		if i > 0 && fr.Steps[i-1].FileOut != "" {
			stepArgs = []string{fr.Steps[i-1].FileOut}
		}
		so := o
		if i > 0 {
			so.Out = "" // 流程中间步不继承 -o，避免把中间产物写到用户指定位置
		}
		r := runEntry(e, stepArgs, so)
		fr.Steps = append(fr.Steps, r)
		if !o.JSON {
			hdr := ""
			if len(f.Steps) > 1 {
				hdr = fmt.Sprintf("==> [%s] %s  %s", e.Code, e.Name, strings.Join(stepArgs, " "))
			}
			printResult(r, o, hdr)
		}
		if !r.OK {
			fr.Exit = r.Exit
			break // 前一步失败就不再按不存在的产物继续
		}
	}
	fr.OK = fr.Exit == 0
	return fr
}

func printList() {
	fmt.Printf("pdfa 工具箱 · 能力目录 v%s\n\n", cat.Version)
	fmt.Println("直接敲动词或代码即可：kit check a.pdf / kit C1 a.pdf / kit a.pdf（速览）")
	fmt.Println()
	group := ""
	for _, e := range cat.Codes {
		if e.Group != group {
			group = e.Group
			fmt.Printf("【%s】\n", group)
		}
		mark := "  "
		if _, err := exec.LookPath(e.Bin); err != nil {
			mark = "× "
		}
		fmt.Printf("  %s%-8s %-4s %-14s %s\n", mark, e.Alias, e.Code, e.Name, e.Example)
	}
	fmt.Println("\n【组合流程】")
	for _, f := range cat.Flows {
		fmt.Printf("    %-8s %-4s %-14s %s\n", f.Alias, f.Code, f.Name, f.Desc)
	}
	fmt.Println("\n通用选项: -o 输出  --json 机器回执  --dry 只看命令  -v 显示命令  -q 安静")
	fmt.Println("× = 缺可选包；kit doctor 查看装包提示")
}

func printInfo(token string) {
	if e, ok := findCode(token); ok {
		fmt.Printf("%s (%s)  %s\n", e.Alias, e.Code, e.Name)
		fmt.Printf("分组   : %s\n所属包 : %s\n实际调用: %s %s %s\n", e.Group, e.Pkg, e.Bin,
			strings.Join(e.Args, " "), strings.Join(e.DefaultArgs, " "))
		fmt.Printf("说明   : %s\n示例   : %s\n", e.Desc, e.Example)
		return
	}
	if f, ok := findFlow(token); ok {
		fmt.Printf("%s (%s)  %s\n", f.Alias, f.Code, f.Name)
		fmt.Printf("步骤   : %s\n说明   : %s\n", strings.Join(f.Steps, " → "), f.Desc)
		return
	}
	fmt.Fprintln(os.Stderr, "未知代码:", token)
	os.Exit(2)
}

func doctor() {
	missing := map[string]bool{}
	all := append([]Entry{}, cat.Codes...)
	for _, e := range all {
		mark := "✓"
		if _, err := exec.LookPath(e.Bin); err != nil {
			mark = "×"
			missing[e.Pkg] = true
		}
		fmt.Printf("%s %-8s %-4s %-14s %s\n", mark, e.Alias, e.Code, e.Name, e.Pkg)
	}
	if len(missing) > 0 {
		fmt.Println("\n缺可选包时在发布包目录执行：PACKAGES_DIR=<发布包目录> ./install.sh <前缀> --with-optional")
	}
}

func dist(a, b string) int {
	la, lb := len(a), len(b)
	dp := make([]int, lb+1)
	for j := range dp {
		dp[j] = j
	}
	for i := 1; i <= la; i++ {
		prev := dp[0]
		dp[0] = i
		for j := 1; j <= lb; j++ {
			tmp := dp[j]
			cost := 1
			if a[i-1] == b[j-1] {
				cost = 0
			}
			v := dp[j] + 1
			if dp[j-1]+1 < v {
				v = dp[j-1] + 1
			}
			if prev+cost < v {
				v = prev + cost
			}
			dp[j] = v
			prev = tmp
		}
	}
	return dp[lb]
}

func suggest(bad string) {
	best := ""
	bd := 99
	for _, e := range cat.Codes {
		for _, c := range []string{e.Alias, e.Code} {
			if d := dist(strings.ToLower(bad), strings.ToLower(c)); d < bd {
				bd, best = d, c
			}
		}
	}
	for _, f := range cat.Flows {
		for _, c := range []string{f.Alias, f.Code} {
			if d := dist(strings.ToLower(bad), strings.ToLower(c)); d < bd {
				bd, best = d, c
			}
		}
	}
	if bd <= 3 {
		fmt.Fprintf(os.Stderr, "未知 %q；你是不是想输入 %q？\n", bad, best)
	} else {
		fmt.Fprintf(os.Stderr, "未知 %q；kit list 查看全部代码\n", bad)
	}
}

func emitJSON(v any) {
	b, _ := json.MarshalIndent(v, "", "  ")
	fmt.Println(string(b))
}

func main() {
	load()
	o, rest := parseFlags(os.Args[1:])
	if len(rest) == 0 {
		if o.JSON {
			emitJSON(cat)
		} else {
			printList()
		}
		return
	}
	cmd := rest[0]
	args := rest[1:]
	switch cmd {
	case "list", "ls":
		if o.JSON {
			emitJSON(cat)
		} else {
			printList()
		}
		return
	case "doctor", "check-env":
		doctor()
		return
	case "info", "help":
		if len(args) > 0 {
			printInfo(args[0])
		} else {
			printList()
		}
		return
	}
	if e, ok := findCode(cmd); ok {
		r := runEntry(e, args, o)
		if o.JSON {
			emitJSON(r)
		} else {
			printResult(r, o, "")
		}
		os.Exit(r.Exit)
	}
	if f, ok := findFlow(cmd); ok {
		fr := runFlow(f, args, o)
		if o.JSON {
			emitJSON(fr)
		}
		os.Exit(fr.Exit)
	}
	// 没敲代码而是直接给文件 → 默认速览（F0）
	if len(expand([]string{cmd})) > 0 {
		if _, err := os.Stat(expand([]string{cmd})[0]); err == nil {
			fr := runFlow(mustFlow("summary"), append([]string{cmd}, args...), o)
			if o.JSON {
				emitJSON(fr)
			}
			os.Exit(fr.Exit)
		}
	}
	suggest(cmd)
	os.Exit(2)
}

func mustFlow(alias string) Flow {
	f, _ := findFlow(alias)
	return f
}

/*
Copyright 2025 Pouya Vedadiyan.

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/

// Command pgtokens renames the token constants that goyacc generates for
// postgres.y (const SELECT = 57xxx) to pgSELECT, so that both grammars can
// live in package sqlparser without their token names colliding.
package main

import (
	"fmt"
	"os"
	"regexp"
)

var tokenConst = regexp.MustCompile(`(?m)^const ([A-Z][A-Za-z0-9_]*) = (\d+)$`)

func main() {
	if len(os.Args) != 2 {
		fmt.Fprintln(os.Stderr, "usage: pgtokens <generated parser file>")
		os.Exit(2)
	}
	path := os.Args[1]
	src, err := os.ReadFile(path)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	out := tokenConst.ReplaceAll(src, []byte("const pg$1 = $2"))
	if err := os.WriteFile(path, out, 0o644); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}

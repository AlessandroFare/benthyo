/** @type {import('tailwindcss').Config} */
export default {
  darkMode: ["class"],
  content: ["./index.html", "./src/**/*.{js,ts,jsx,tsx}"],
  theme: {
    extend: {
      colors: {
        border: "hsl(var(--border))",
        input: "hsl(var(--input))",
        ring: "hsl(var(--ring))",
        background: "hsl(var(--background))",
        foreground: "hsl(var(--foreground))",
        primary: {
          DEFAULT: "hsl(var(--primary))",
          foreground: "hsl(var(--primary-foreground))",
        },
        signal: {
          DEFAULT: "hsl(var(--signal))",
          foreground: "hsl(var(--signal-foreground))",
        },
        secondary: {
          DEFAULT: "hsl(var(--secondary))",
          foreground: "hsl(var(--secondary-foreground))",
        },
        destructive: {
          DEFAULT: "hsl(var(--destructive))",
          foreground: "hsl(var(--destructive-foreground))",
        },
        muted: {
          DEFAULT: "hsl(var(--muted))",
          foreground: "hsl(var(--muted-foreground))",
        },
        accent: {
          DEFAULT: "hsl(var(--accent))",
          foreground: "hsl(var(--accent-foreground))",
        },
        popover: {
          DEFAULT: "hsl(var(--popover))",
          foreground: "hsl(var(--popover-foreground))",
        },
        card: {
          DEFAULT: "hsl(var(--card))",
          foreground: "hsl(var(--card-foreground))",
        },
        water: "hsl(var(--water))",
        contour: "hsl(var(--contour))",
        deep: "hsl(var(--deep))",
        rule: "hsl(var(--rule))",
        status: {
          ok: "var(--status-ok)",
          "ok-bg": "var(--status-ok-bg)",
          warn: "var(--status-warn)",
          "warn-bg": "var(--status-warn-bg)",
          err: "var(--status-err)",
          "err-bg": "var(--status-err-bg)",
        },
        sidebar: {
          DEFAULT: "hsl(var(--sidebar-bg))",
          foreground: "hsl(var(--sidebar-fg))",
          border: "hsl(var(--sidebar-border))",
          muted: "hsl(var(--sidebar-muted))",
        },
        /* Legacy aliases: any missed ocean/navy class still resolves to chart tones. */
        ocean: {
          50: "hsl(var(--water))",
          100: "hsl(var(--water))",
          200: "hsl(var(--contour))",
          300: "hsl(var(--contour))",
          400: "hsl(var(--contour))",
          500: "hsl(var(--primary))",
          600: "hsl(var(--primary))",
          700: "hsl(var(--primary))",
          800: "hsl(var(--primary))",
          900: "hsl(var(--primary))",
          950: "hsl(var(--primary))",
        },
        navy: {
          DEFAULT: "hsl(var(--primary))",
          light: "hsl(var(--deep))",
          dark: "hsl(var(--foreground))",
        },
      },
      borderRadius: {
        sm: "10px",
        DEFAULT: "10px",
        md: "10px",
        lg: "14px",
        xl: "18px",
        "2xl": "26px",
        full: "9999px",
      },
      fontFamily: {
        sans: ["Plus Jakarta Sans", "Plus Jakarta Sans Fallback", "Segoe UI", "system-ui", "-apple-system", "sans-serif"],
        serif: ["Plus Jakarta Sans", "Plus Jakarta Sans Fallback", "Segoe UI", "system-ui", "sans-serif"],
        display: ["Plus Jakarta Sans", "Plus Jakarta Sans Fallback", "Segoe UI", "system-ui", "sans-serif"],
        mono: ["JetBrains Mono", "ui-monospace", "SFMono-Regular", "Menlo", "monospace"],
      },
      keyframes: {
        "accordion-down": {
          from: { height: "0" },
          to: { height: "var(--radix-accordion-content-height)" },
        },
        "accordion-up": {
          from: { height: "var(--radix-accordion-content-height)" },
          to: { height: "0" },
        },
        "fade-in": {
          from: { opacity: "0" },
          to: { opacity: "1" },
        },
      },
      animation: {
        "accordion-down": "accordion-down 0.2s ease-out",
        "accordion-up": "accordion-up 0.2s ease-out",
        "fade-in": "fade-in 0.2s ease-out both",
      },
    },
  },
  plugins: [require("tailwindcss-animate")],
};

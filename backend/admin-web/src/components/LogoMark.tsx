/** Logo SparMate: hai găng chạm nhau. Nguồn gốc: frontend/assets/brand/sparmate-icon.svg */
export function LogoMark() {
  const glove = (
    <>
      <rect x="8" y="88" width="26" height="46" rx="7" fill="#FFE3D6" />
      <rect x="24" y="78" width="76" height="64" rx="30" fill="#FFFFFF" />
      <path d="M56 126 C68 117 84 117 94 124" fill="none" stroke="#EC5A1C" strokeWidth="6" strokeLinecap="round" />
    </>
  );
  return (
    <svg viewBox="0 0 200 200" width="100%" height="100%" aria-hidden focusable="false">
      <g transform="translate(16 23.56) scale(0.84)">
        {glove}
        <g transform="translate(200 0) scale(-1 1)">{glove}</g>
        <path d="M100 64 L100 40 M84 68 L74 50 M116 68 L126 50" fill="none" stroke="#FFD25A" strokeWidth="7" strokeLinecap="round" />
      </g>
    </svg>
  );
}

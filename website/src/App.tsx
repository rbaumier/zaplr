import { HomeV2 } from '@/pages/HomeV2'
import { Logo } from '@/pages/Logo'

function App() {
  const path = window.location.pathname

  if (path === '/logo') {
    return <Logo />
  }

  return <HomeV2 />
}

export default App

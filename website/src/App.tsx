import { BrowserRouter as Router, Routes, Route } from 'react-router-dom'
import { Home } from '@/pages/Home'
import { HomeV2 } from '@/pages/HomeV2'

function App() {
  return (
    <Router>
      <div className="min-h-screen">
        <Routes>
          <Route path="/" element={<Home />} />
          <Route path="/v2" element={<HomeV2 />} />
        </Routes>
      </div>
    </Router>
  )
}

export default App

import { useState, useRef, useEffect } from 'react'
import axios from 'axios'
import reactLogo from './assets/react.svg'
import viteLogo from './assets/vite.svg'
import './App.css'

function App() {
  const [image, setImage] = useState(null);
  const [file, setFile] = useState(null);
  const [isAnalyzing, setIsAnalyzing] = useState(false);
  const [result, setResult] = useState(null);
  const [isCameraOpen, setIsCameraOpen] = useState(false);
  
  const fileInputRef = useRef(null);
  const videoRef = useRef(null);
  const canvasRef = useRef(null);

  // Load last result on startup
  useEffect(() => {
    const savedResult = localStorage.getItem('last_plant_result');
    const savedImage = localStorage.getItem('last_plant_image');
    if (savedResult) setResult(JSON.parse(savedResult));
    if (savedImage) setImage(savedImage);
  }, []);

  // Save result when it changes
  useEffect(() => {
    if (result) localStorage.setItem('last_plant_result', JSON.stringify(result));
    if (image && image.startsWith('data:')) localStorage.setItem('last_plant_image', image);
  }, [result, image]);

  const handleFileChange = (event) => {
    const selectedFile = event.target.files[0];
    if (selectedFile) {
      setFile(selectedFile);
      const imageUrl = URL.createObjectURL(selectedFile);
      setImage(imageUrl);
      setResult(null);
      setIsCameraOpen(false);
      
      // Convert to base64 for storage
      const reader = new FileReader();
      reader.onloadend = () => localStorage.setItem('last_plant_image', reader.result);
      reader.readAsDataURL(selectedFile);
    }
  };

  const startCamera = async () => {
    setIsCameraOpen(true);
    setImage(null);
    setResult(null);
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ 
        video: { facingMode: 'environment' }
      });
      if (videoRef.current) videoRef.current.srcObject = stream;
    } catch (err) {
      alert("Camera access denied.");
      setIsCameraOpen(false);
    }
  };

  const capturePhoto = () => {
    const video = videoRef.current;
    const canvas = canvasRef.current;
    if (video && canvas) {
      canvas.width = video.videoWidth;
      canvas.height = video.videoHeight;
      canvas.getContext('2d').drawImage(video, 0, 0);
      const dataUrl = canvas.toDataURL('image/jpeg');
      setImage(dataUrl);
      localStorage.setItem('last_plant_image', dataUrl);
      
      canvas.toBlob((blob) => {
        setFile(new File([blob], "capture.jpg", { type: "image/jpeg" }));
        const stream = video.srcObject;
        stream.getTracks().forEach(track => track.stop());
        setIsCameraOpen(false);
      }, 'image/jpeg');
    }
  };

  const handleAnalyze = async () => {
    if (!file && !image) return;
    setIsAnalyzing(true);
    setResult(null);
    
    try {
      const formData = new FormData();
      if (file) {
        formData.append('file', file);
      } else if (image.startsWith('data:')) {
        const res = await fetch(image);
        const blob = await res.blob();
        formData.append('file', new File([blob], "image.jpg", { type: "image/jpeg" }));
      }

      const response = await axios.post('http://localhost:8000/detect', formData);
      setResult(response.data);
    } catch (error) {
      setResult({ name: "Error", condition: "Analysis failed. Check backend.", confidence: "0%", treatment: "Try again." });
    } finally {
      setIsAnalyzing(false);
    }
  };

  return (
    <div className="min-h-screen bg-[#131314] text-[#e3e3e3] flex flex-col items-center p-8 font-sans">
      <header className="flex flex-col items-center mt-8 gap-4 text-center">
        <h1 className="text-4xl font-bold tracking-tight text-white">
          Plant Detect <span className="text-green-500">Pro</span>
        </h1>
        <p className="text-gray-400 text-sm">Expert AI Diagnosis (Data Saved)</p>
      </header>

      <main className="mt-8 w-full max-w-md">
        <input type="file" ref={fileInputRef} onChange={handleFileChange} accept="image/*" className="hidden" />
        
        <div className="relative overflow-hidden border-2 border-dashed border-gray-700 rounded-3xl min-h-[320px] flex flex-col items-center justify-center bg-[#1c1c1f] shadow-2xl">
          {isCameraOpen ? (
            <div className="w-full h-full flex flex-col items-center">
              <video ref={videoRef} autoPlay playsInline className="w-full h-[320px] object-contain rounded-2xl" />
              <button onClick={capturePhoto} className="absolute bottom-4 bg-white text-black p-4 rounded-full shadow-xl">
                <div className="w-6 h-6 border-4 border-black rounded-full" />
              </button>
            </div>
          ) : image ? (
            <img src={image} alt="Selected" className="absolute inset-0 w-full h-full object-contain p-2" />
          ) : (
            <div className="text-center p-6 space-y-4">
              <button onClick={startCamera} className="bg-green-600 text-white px-6 py-3 rounded-xl font-bold w-full">Open Real-time Camera</button>
              <button onClick={() => fileInputRef.current.click()} className="text-gray-400 text-sm">Or upload from gallery</button>
            </div>
          )}
        </div>
        
        <canvas ref={canvasRef} className="hidden" />

        <button 
          onClick={handleAnalyze}
          disabled={isAnalyzing || isCameraOpen || (!file && !image)}
          className={`w-full mt-6 font-bold py-4 px-6 rounded-2xl transition-all ${image && !isAnalyzing ? 'bg-green-600 text-white' : 'bg-gray-800 text-gray-500'}`}
        >
          {isAnalyzing ? "Analyzing..." : "Run AI Diagnosis"}
        </button>

        {result && (
          <div className="mt-6 p-6 bg-green-900/10 border border-green-500/20 rounded-3xl">
            <h2 className="text-green-400 font-bold text-2xl">{result.name}</h2>
            <p className="text-gray-400 text-xs mb-4">{result.confidence} Confidence</p>
            <div className="space-y-4">
              <div><span className="text-gray-500 text-xs uppercase">Diagnosis</span><p className="text-gray-200">{result.condition}</p></div>
              <div><span className="text-gray-500 text-xs uppercase">Treatment</span><p className="text-gray-200">{result.treatment}</p></div>
            </div>
          </div>
        )}

        {image && !isAnalyzing && (
          <button onClick={() => {setImage(null); setFile(null); setResult(null); localStorage.clear();}} className="w-full mt-4 text-xs text-gray-600">Clear History</button>
        )}
      </main>
    </div>
  )
}

export default App
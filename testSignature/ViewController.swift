//
//  ViewController.swift
//  testSignature
//
//  Created by Moataz Adel Mahfouz on 04/09/2025.
//

import UIKit
import PDFKit
import Photos

class ViewController: UIViewController {

    let pdfView = PDFView()
    private var floatingButton: UIButton!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "PDF Viewer"
        view.backgroundColor = .systemBackground
        showPDF()
    }
    
    func showPDF() {
        pdfView.frame =  view.bounds
        pdfView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        view.addSubview(pdfView)
        if let pdfLink = getPDFLink() {
            pdfView.document = PDFDocument(url: pdfLink)
        }
        
        // Add floating action button
        setupFloatingButton()

    }
    
    func getPDFLink() -> URL? {
        if let pdfURL = Bundle.main.url(forResource: "Stocks", withExtension: "pdf") {
            return pdfURL
        } else {
            return nil
        }
    }
    
    // MARK: - Floating Button Setup
    private func setupFloatingButton() {
        floatingButton = UIButton(type: .system)
        floatingButton.setImage(UIImage(systemName: "plus"), for: .normal)
        floatingButton.tintColor = .white
        floatingButton.backgroundColor = .systemBlue
        floatingButton.layer.cornerRadius = 30
        floatingButton.layer.shadowColor = UIColor.black.cgColor
        floatingButton.layer.shadowOpacity = 0.3
        floatingButton.layer.shadowOffset = CGSize(width: 2, height: 2)
        floatingButton.layer.shadowRadius = 4
        floatingButton.addTarget(self, action: #selector(openSignaturePad), for: .touchUpInside)
        
        view.addSubview(floatingButton)
        
        // Auto Layout constraints
        floatingButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            floatingButton.widthAnchor.constraint(equalToConstant: 60),
            floatingButton.heightAnchor.constraint(equalToConstant: 60),
            floatingButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            floatingButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20)
        ])
    }
    
    @objc func openSignaturePad() {
        let alert = UIAlertController(
            title: "Add Signature",
            message: "Would you like to create a new signature or choose from gallery?",
            preferredStyle: .actionSheet
        )
        
        // Option 1: Draw a new signature
        alert.addAction(UIAlertAction(title: "Create New Signature", style: .default, handler: { [weak self] _ in
            self?.openDrawingPad()
        }))
        
        // Option 2: Choose from photo gallery
        alert.addAction(UIAlertAction(title: "Choose From Gallery", style: .default, handler: { [weak self] _ in
            self?.openGallery()
        }))
        
        // Cancel
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: nil))
        
        // iPad support
        if let popoverController = alert.popoverPresentationController {
            popoverController.sourceView = floatingButton
            popoverController.sourceRect = floatingButton.bounds
        }
        
        present(alert, animated: true)
    }
    
    private func openGallery() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        
        switch status {
        case .notDetermined:
            // First time asking for permission
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] newStatus in
                DispatchQueue.main.async {
                    if newStatus == .authorized || newStatus == .limited {
                        self?.presentImagePicker()
                    } else {
                        self?.showPermissionDeniedAlert()
                    }
                }
            }
            
        case .authorized, .limited:
            // Permission already granted
            presentImagePicker()
            
        case .denied, .restricted:
            // User previously denied access
            showPermissionDeniedAlert()
            
        @unknown default:
            break
        }
    }
    private func presentImagePicker() {
        let picker = UIImagePickerController()
        picker.delegate = self
        picker.sourceType = .photoLibrary
        picker.allowsEditing = false
        present(picker, animated: true)
    }
    
    private func showPermissionDeniedAlert() {
        let alert = UIAlertController(
            title: "Photo Access Needed",
            message: "Please allow access to your photo library in Settings to select a signature image.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Open Settings", style: .default, handler: { _ in
            if let appSettings = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(appSettings)
            }
        }))
        
        present(alert, animated: true)
    }
    
    private func openDrawingPad() {
        let signatureVC = SignatureViewController()
        signatureVC.onSave = { [weak self] signatureImage in
            self?.addSignatureToPDF(signatureImage)
        }
        self.navigationController?.pushViewController(signatureVC, animated: true)
    }
    
    /// Insert the signature image into the PDF by drawing directly on the page
    private func addSignatureToPDF(_ signatureImage: UIImage) {
        guard let pdfDocument = pdfView.document, let page = pdfDocument.page(at: 0) else {
            print("❌ No PDF document or page found.")
            return
        }
        
        // Get the page size
        let pdfBounds = page.bounds(for: .mediaBox)
        
        // Start a new graphics context at the PDF page size
        UIGraphicsBeginImageContextWithOptions(pdfBounds.size, false, 0.0)
        guard let context = UIGraphicsGetCurrentContext() else { return }
        
        // ✅ Flip the context so that PDF (bottom-left) matches UIKit (top-left)
        context.translateBy(x: 0, y: pdfBounds.height)
        context.scaleBy(x: 1.0, y: -1.0)
        
        // Draw the original PDF page
        page.draw(with: .mediaBox, to: context)
        
        // --- Define the signature position ---
        // Example: Bottom-right with 20pt padding
        // --- Define the signature position (BOTTOM LEFT) ---
        let signatureWidth: CGFloat = 200
        let signatureHeight: CGFloat = 100
        let padding: CGFloat = 70
        
        let signatureRect = CGRect(
            x: padding,           // ✅ Bottom-left horizontally
            y: padding,           // ✅ Bottom-left vertically
            width: signatureWidth,
            height: signatureHeight
        )
        
        // Draw the signature image
        context.draw(signatureImage.cgImage!, in: signatureRect)
        
        // Get the updated image of the entire page
        if let updatedPageImage = UIGraphicsGetImageFromCurrentImageContext() {
            UIGraphicsEndImageContext()
            
            // Replace the old page with a new one containing the signature
            if let newPage = PDFPage(image: updatedPageImage) {
                pdfDocument.removePage(at: 0)
                pdfDocument.insert(newPage, at: 0)
                pdfView.document = pdfDocument
            }
        } else {
            UIGraphicsEndImageContext()
            print("❌ Failed to create updated PDF page image.")
        }
    }


}
extension ViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)
        
        if let selectedImage = info[.originalImage] as? UIImage {
            addSignatureToPDF(selectedImage)
        }
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
}


class SignatureViewController: UIViewController {
    var onSave: ((UIImage) -> Void)?
    
    private var signaturePad = SignatureDrawingView()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Sign Document"
        view.backgroundColor = .white
        
        signaturePad.frame = view.bounds
        signaturePad.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(signaturePad)
        
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Clear",
            style: .plain,
            target: self,
            action: #selector(clearSignature)
        )
        
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Save",
            style: .done,
            target: self,
            action: #selector(saveSignature)
        )
    }
    
    @objc func clearSignature() {
        signaturePad.clear()
    }
    
    @objc func saveSignature() {
        if let signatureImage = signaturePad.exportSignature() {
            onSave?(signatureImage)
            self.navigationController?.popViewController(animated: true)
        }
    }
}

class SignatureDrawingView: UIView {
    
    private var lines: [[CGPoint]] = [] // Stores all strokes
    
    // Appearance
    var strokeColor: UIColor = .black
    var lineWidth: CGFloat = 2.0
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        self.backgroundColor = .white
        self.isMultipleTouchEnabled = false  // ✅ Only track one finger/mouse
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        self.backgroundColor = .white
        self.isMultipleTouchEnabled = false
    }
    
    // MARK: - Touch Handling
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let touch = touches.first {
            let point = touch.location(in: self)
            lines.append([point])  // Start new stroke
        }
    }
    
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let touch = touches.first {
            let point = touch.location(in: self)
            guard var lastLine = lines.popLast() else { return }
            lastLine.append(point)
            lines.append(lastLine)
            setNeedsDisplay()
        }
    }
    
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        // Nothing special needed here for now
    }
    
    // MARK: - Draw
    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        
        context.setStrokeColor(strokeColor.cgColor)
        context.setLineWidth(lineWidth)
        context.setLineCap(.round)
        
        for line in lines {
            guard let firstPoint = line.first else { continue }
            context.beginPath()
            context.move(to: firstPoint)
            for point in line.dropFirst() {
                context.addLine(to: point)
            }
            context.strokePath()
        }
    }
    
    // MARK: - Clear Signature
    func clear() {
        lines.removeAll()
        setNeedsDisplay()
    }
    
    // MARK: - Export as UIImage
    func exportSignature() -> UIImage? {
        UIGraphicsBeginImageContextWithOptions(bounds.size, false, 0.0)
        drawHierarchy(in: bounds, afterScreenUpdates: true)
        let signatureImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return signatureImage
    }
    
}


